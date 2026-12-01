require "aws-sdk-s3"
require "uri"

module StorageExperiment
  BUCKET = "testbench-pdf"
  def self.options
    endpoint = URI(ENV.fetch("TESTBENCH_S3_ENDPOINT"))
    raise "Only loopback HTTP is allowed" unless endpoint.scheme == "http" && endpoint.host == "127.0.0.1" && endpoint.port > 1024
    options = {
      endpoint: endpoint.to_s, region: "us-east-1", force_path_style: true,
      access_key_id: ENV.fetch("TESTBENCH_S3_ACCESS_KEY"),
      secret_access_key: ENV.fetch("TESTBENCH_S3_SECRET_KEY"),
      retry_limit: 0, http_open_timeout: 2, http_read_timeout: 30
    }
    # Diagnostic arm only: ask the SDK pool to expire idle connections immediately.
    options[:http_idle_timeout] = 0 if ENV["TESTBENCH_S3_IDLE_TIMEOUT_ZERO"] == "1"
    options
  end

  def self.client
    Aws::S3::Client.new(**options)
  end
end
