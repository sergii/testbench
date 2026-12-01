require_relative "client"
require "securerandom"
deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 90
client = StorageExperiment.client
bucket = StorageExperiment::BUCKET
key = "ready-#{SecureRandom.hex(8)}"
loop do
  begin
    begin
      client.create_bucket(bucket: bucket)
    rescue Aws::S3::Errors::BucketAlreadyOwnedByYou
      # A previous attempt created the bucket.
    end
    client.put_object(bucket: bucket, key: key, body: "ready")
    raise "Readiness bytes differ" unless client.get_object(bucket: bucket, key: key).body.read == "ready"
    client.delete_object(bucket: bucket, key: key)
    break
  rescue StandardError => e
    raise e if Process.clock_gettime(Process::CLOCK_MONOTONIC) >= deadline
    sleep 1
  end
end
