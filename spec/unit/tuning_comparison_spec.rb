require "spec_helper"
require_relative "../../lib/testbench/tuning_comparison"

RSpec.describe Testbench::TuningComparison do
  def result(settings: {}, median: 10)
    { "format_version" => 1, "status" => "passed", "options" => { "workload" => "synthetic-db", "examples" => 1000, "seed" => 12345, "runs" => 3, "warmup" => 1 },
      "example_count" => 1000, "workload_sha256" => "test", "example_ids_sha256" => "ids",
      "statistics" => { "median" => median },
      "environment" => { "git_sha" => "abc", "ruby" => "ruby", "ruby_platform" => "linux",
        "os" => "Linux", "docker" => "docker", "postgres_image" => "sha256:abc",
        "postgres" => { "version" => "PostgreSQL", "settings" => { "fsync" => "on", "synchronous_commit" => "on", "full_page_writes" => "on", "shared_buffers" => "16384" }.merge(settings) },
        "lock_sha256" => "lock", "schema_sha256" => "schema", "db_port" => "55433",
        "postgres_storage" => "volume:/var/lib/postgresql;", "postgres_data_filesystem" => "ext2/ext3" } }
  end

  it "accepts one declared setting change" do
    comparison = described_class.compare("fsync", result, result(settings: { "fsync" => "off" }, median: 5))
    expect(comparison.values_at("speedup", "durability_reduced")).to eq([2, true])
  end

  it "accepts a buffer change with durability intact" do
    expect(described_class.compare("shared_buffers", result, result(settings: { "shared_buffers" => "32768" }))["durability_reduced"]).to be(false)
  end

  it "rejects multiple setting changes" do
    expect { described_class.compare("fsync", result, result(settings: { "fsync" => "off", "synchronous_commit" => "off" })) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects a no-op candidate" do
    expect { described_class.compare("fsync", result, result) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects changed storage" do
    candidate = result(settings: { "fsync" => "off" })
    candidate["environment"]["postgres_data_filesystem"] = "tmpfs"
    expect { described_class.compare("fsync", result, candidate) }.to raise_error(Testbench::Benchmark::Error)
  end
  it "accepts the exact auto-sized WAL buffer change" do
    comparison = described_class.compare("shared_buffers", result(settings: { "wal_buffers" => "512" }), result(settings: { "shared_buffers" => "32768", "wal_buffers" => "1024" }))
    expect(comparison["derived_settings"]).to eq("wal_buffers" => %w[512 1024])
  end

  it "rejects unrelated or unexpected WAL buffer changes" do
    expect { described_class.compare("shared_buffers", result(settings: { "wal_buffers" => "512" }), result(settings: { "shared_buffers" => "32768", "wal_buffers" => "2048" })) }.to raise_error(Testbench::Benchmark::Error)
  end
end
