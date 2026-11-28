require "spec_helper"
require_relative "../../lib/testbench/fixtures_comparison"

RSpec.describe Testbench::FixturesComparison do
  def result(strategy, median: 10)
    env = %w[git_sha ruby postgres postgres_image schema_sha256 lock_sha256].to_h { |key| [key, "same"] }
    env.merge!("setup_strategy" => strategy, "db_port" => "55433", "postgres_storage" => "volume:/var/lib/postgresql;", "postgres_data_filesystem" => "ext2/ext3")
    { "format_version" => 1, "status" => "passed", "example_count" => 100, "workload_sha256" => "same", "example_ids_sha256" => "ids",
      "options" => { "workload" => "synthetic-persisted-setup", "setup_strategy" => strategy },
      "statistics" => { "median" => median }, "environment" => env }
  end

  it "compares shared persisted setup" do
    expect(described_class.compare(result("per_example"), result("shared_graph", median: 5))["speedup"]).to eq(2)
  end

  it "compares YAML fixture setup" do
    expect(described_class.compare(result("per_example"), result("yaml_fixtures", median: 2))["speedup"]).to eq(5)
  end

  it "rejects mismatched storage" do
    candidate = result("shared_graph")
    candidate["environment"]["postgres_data_filesystem"] = "tmpfs"
    expect { described_class.compare(result("per_example"), candidate) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects mismatched strategy evidence" do
    candidate = result("yaml_fixtures")
    candidate["environment"]["setup_strategy"] = "shared_graph"
    expect { described_class.compare(result("per_example"), candidate) }.to raise_error(Testbench::Benchmark::Error)
  end
end
