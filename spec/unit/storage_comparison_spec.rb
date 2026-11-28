require "spec_helper"
require_relative "../../lib/testbench/storage_comparison"

RSpec.describe Testbench::StorageComparison do
  def result(storage:, filesystem:, median:)
    metadata = {
      "git_sha" => "abc", "ruby" => "ruby", "ruby_platform" => "linux",
      "os" => "Linux", "docker" => "docker", "postgres_image" => "sha256:abc",
      "postgres" => { "settings" => { "fsync" => "on", "full_page_writes" => "on", "synchronous_commit" => "on" } },
      "lock_sha256" => "lock", "schema_sha256" => "schema", "db_port" => "55433",
      "postgres_storage" => storage, "postgres_data_filesystem" => filesystem
    }
    { "format_version" => 1, "status" => "passed", "options" => { "workload" => "synthetic-db", "examples" => 1000, "runs" => 3, "warmup" => 1, "seed" => 12345 },
      "example_count" => 1000, "workload_sha256" => "spec", "example_ids_sha256" => "ids",
      "environment" => metadata, "statistics" => { "median" => median } }
  end

  let(:disk) { result(storage: "volume:/var/lib/postgresql;", filesystem: "ext2/ext3", median: 10) }
  let(:tmpfs) { result(storage: 'tmpfs={"/var/lib/postgresql":"size=1073741824"}', filesystem: "tmpfs", median: 5) }

  it("compares matching runs") { expect(described_class.compare(disk, tmpfs)["speedup"]).to eq(2) }
  it "rejects a changed PostgreSQL setting" do
    tmpfs["environment"]["postgres"]["settings"]["fsync"] = "off"
    expect { described_class.compare(disk, tmpfs) }.to raise_error(Testbench::Benchmark::Error)
  end
  it "rejects a falsely labelled tmpfs run" do
    tmpfs["environment"]["postgres_data_filesystem"] = "ext2/ext3"
    expect { described_class.compare(disk, tmpfs) }.to raise_error(Testbench::Benchmark::Error)
  end
  it "rejects missing environment evidence" do
    tmpfs["environment"].delete("postgres_image")
    expect { described_class.compare(disk, tmpfs) }.to raise_error(Testbench::Benchmark::Error)
  end
end
