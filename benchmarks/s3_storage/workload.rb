require "json"
require "digest"
require "base64"
require "stringio"
require "net/http"
require "fileutils"
require "securerandom"
require_relative "client"

abort "Disposable test database required" unless Rails.env.test? &&
  ENV["TESTBENCH_EXPERIMENT_DB"] == "1" && ENV["TESTBENCH_DB_HOST"] == "127.0.0.1" &&
  ENV.fetch("TESTBENCH_DB_PORT").to_i > 1024 && ENV["TESTBENCH_DB_PORT"] != "55432"
abort "Unexpected database" unless ActiveRecord::Base.connection_db_config.database == "testbench_test"

# Valid one-page PDF with deterministic padding inside a PDF comment.
def pdf(size)
  body = "%PDF-1.4\n".b
  body << "%" << ("x" * [size - 512, 0].max) << "\n"
  objects = [
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 200] /Resources << >> /Contents 4 0 R >>",
    "<< /Length 0 >>\nstream\nendstream"
  ]
  offsets = objects.each_with_index.map do |obj, i|
    offset = body.bytesize
    body << "#{i + 1} 0 obj\n#{obj}\nendobj\n"
    offset
  end
  xref = body.bytesize
  body << "xref\n0 5\n0000000000 65535 f \n"
  offsets.each { |offset| body << format("%010d 00000 n \n", offset) }
  body << "trailer\n<< /Size 5 /Root 1 0 R >>\nstartxref\n#{xref}\n%%EOF\n"
end

def clock
  Process.clock_gettime(Process::CLOCK_MONOTONIC)
end

def timed(samples, operation)
  started = clock
  result = yield
  samples[operation] << (clock - started) * 1000
  result
end

def assert(value, message)
  raise message unless value
end

backend = ENV.fetch("TESTBENCH_S3_BACKEND")
config = if backend == "disk"
  { service: "Disk", root: ENV.fetch("TESTBENCH_S3_DISK_ROOT") }
else
  { service: "S3", bucket: StorageExperiment::BUCKET, **StorageExperiment.options }
end
registry = ActiveStorage::Service::Registry.new("bench" => config)
service = registry.fetch("bench")
ActiveStorage::Blob.services = registry
ActiveStorage::Blob.service = service
# Only the isolated experiment database is touched.
ActiveStorage::Blob.where(service_name: "bench").delete_all

output = { backend: backend, rails: Rails.version, ruby: RUBY_VERSION,
  sdk: Gem.loaded_specs.fetch("aws-sdk-s3").version.to_s, contracts: {}, workloads: [] }
def contract(output, name)
  yield
  output[:contracts][name] = { status: "passed" }
rescue StandardError => e
  output[:contracts][name] = { status: "failed", error: "#{e.class}: #{e.message}" }
end

payload = pdf(100 * 1024)
key = "contract-#{SecureRandom.hex(8)}"
checksum = Base64.strict_encode64(Digest::MD5.digest(payload))
contract(output, "upload") { service.upload(key, StringIO.new(payload), checksum: checksum, content_type: "application/pdf") }
contract(output, "exists") { assert(service.exist?(key), "Object missing") }
contract(output, "download_integrity") { assert(service.download(key) == payload, "Bytes differ") }
contract(output, "range") { assert(service.download_chunk(key, 0..4) == "%PDF-", "Wrong range") }
if backend != "disk"
  client = StorageExperiment.client
  bucket = StorageExperiment::BUCKET
  contract(output, "head_metadata") do
    head = client.head_object(bucket: bucket, key: key)
    assert(head.content_type == "application/pdf" && head.content_length == payload.bytesize, "Metadata differs")
  end
  contract(output, "presigned_get") do
    url = service.url(key, expires_in: 60, disposition: :attachment,
      filename: ActiveStorage::Filename.new("sample.pdf"), content_type: "application/pdf")
    response = Net::HTTP.get_response(URI(url))
    assert(response.code == "200" && response.body.b == payload, "GET status or bytes differ")
    assert(response["content-disposition"].to_s.include?("attachment"), "Disposition missing")
  end
  contract(output, "presigned_put") do
    direct_key = "#{key}-direct"
    url = service.url_for_direct_upload(direct_key, expires_in: 60,
      content_type: "application/pdf", content_length: payload.bytesize, checksum: checksum)
    headers = service.headers_for_direct_upload(direct_key, filename: ActiveStorage::Filename.new("sample.pdf"),
      content_type: "application/pdf", content_length: payload.bytesize, checksum: checksum)
    uri = URI(url)
    request = Net::HTTP::Put.new(uri, headers)
    request.body = payload
    response = Net::HTTP.start(uri.host, uri.port, open_timeout: 3, read_timeout: 30) { |http| http.request(request) }
    assert(response.is_a?(Net::HTTPSuccess), "PUT status #{response.code}")
    assert(service.download(direct_key) == payload, "Direct upload bytes differ")
  ensure
    service.delete(direct_key) if direct_key
  end
  contract(output, "list_objects_v2") do
    assert(client.list_objects_v2(bucket: bucket, prefix: key).contents.any? { |item| item.key == key }, "Key not listed")
  end
  contract(output, "multipart") do
    multipart_key = "#{key}-multipart"
    data = pdf(11 * 1024 * 1024)
    multipart = ActiveStorage::Service.configure(:bench, { bench: config.merge(upload: { multipart_threshold: 5 * 1024 * 1024 }) })
    multipart.upload(multipart_key, StringIO.new(data), content_type: "application/pdf")
    assert(multipart.download(multipart_key) == data, "Multipart bytes differ")
  ensure
    service.delete(multipart_key) if multipart_key
  end
  contract(output, "delete_prefix") do
    prefix = "#{key}-prefix/"
    2.times { |i| service.upload("#{prefix}#{i}", StringIO.new(payload), checksum: checksum) }
    service.delete_prefixed(prefix)
    assert(!service.exist?("#{prefix}0") && !service.exist?("#{prefix}1"), "Prefix cleanup failed")
  end
end
contract(output, "delete") { service.delete(key); assert(!service.exist?(key), "Object remains") }
contract(output, "missing_download") do
  begin
    service.download(key)
  rescue ActiveStorage::FileNotFoundError
    next
  end
  raise "Missing object was not rejected"
end

sizes = ENV.fetch("TESTBENCH_S3_SIZES", "102400,1048576,10485760").split(",").map { |s| Integer(s) }
counts = Integer(ENV.fetch("TESTBENCH_S3_COUNT", "30"))
repeats = Integer(ENV.fetch("TESTBENCH_S3_REPEATS", "3"))
def cycle(payload, samples)
  blob = nil
  timed(samples, "upload_blob") do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(payload),
      filename: "sample.pdf", content_type: "application/pdf", identify: false)
  end
  timed(samples, "download") { assert(blob.download == payload, "PDF integrity failed") }
  timed(samples, "head") { assert(blob.service.exist?(blob.key), "Missing object") }
  timed(samples, "range") { assert(blob.service.download_chunk(blob.key, 0..4) == "%PDF-", "Wrong range") }
  timed(samples, "purge") { blob.purge }
  blob = nil
ensure
  blob&.purge
end
sizes.each do |size|
  data = pdf(size)
  repeats.times do |rep|
    samples = Hash.new { |h, k| h[k] = [] }
    row = { requested_bytes: size, actual_bytes: data.bytesize, repeat: rep + 1, count: counts }
    begin
      cycle(data, Hash.new { |h,k| h[k] = [] }) # Untimed warmup.
      started = clock
      counts.times { cycle(data, samples) }
      row[:wall_seconds] = clock - started
      row[:cycles_per_second] = counts / row[:wall_seconds]
      row[:status] = "passed"
    rescue StandardError => e
      row[:status] = "failed"
      row[:error] = "#{e.class}: #{e.message}"
    ensure
      row[:samples_ms] = samples
      row[:summary] = samples.transform_values do |values|
        sorted = values.sort
        n = sorted.size
        next {} if n.zero?
        { n: n, mean_ms: sorted.sum / n, min_ms: sorted.first, max_ms: sorted.last,
          p50_ms: sorted[(n * 0.50).ceil - 1], p95_ms: sorted[(n * 0.95).ceil - 1],
          p99_ms: sorted[(n * 0.99).ceil - 1] }
      end
      output[:workloads] << row
      File.write(ENV.fetch("TESTBENCH_S3_REPORT"), JSON.pretty_generate(output))
    end
  end
end
File.write(ENV.fetch("TESTBENCH_S3_REPORT"), JSON.pretty_generate(output))
exit 1 if output[:contracts].values.any? { |c| c[:status] == "failed" } ||
  output[:workloads].any? { |w| w[:status] == "failed" }
