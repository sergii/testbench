require "spec_helper"
require_relative "../../lib/testbench/factory_comparison"

RSpec.describe Testbench::FactoryComparison do
  def result(strategy, median: 10)
    env = %w[git_sha ruby postgres postgres_image postgres_storage schema_sha256 lock_sha256].to_h { |key| [key, "same"] }
    env["factory_strategy"] = strategy
    { "format_version" => 1, "status" => "passed", "example_count" => 100, "workload_sha256" => "test",
      "example_ids_sha256" => "ids", "options" => { "workload" => "synthetic-factory-strategies", "factory_strategy" => strategy },
      "statistics" => { "median" => median }, "environment" => env }
  end

  it "compares create with build" do
    expect(described_class.compare(result("create"), result("build", median: 5))["speedup"]).to eq(2)
  end

  it "rejects a changed database setting" do
    candidate = result("build_stubbed")
    candidate["environment"]["postgres"] = "different"
    expect { described_class.compare(result("create"), candidate) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects missing strategy evidence" do
    candidate = result("build")
    candidate["environment"].delete("factory_strategy")
    expect { described_class.compare(result("create"), candidate) }.to raise_error(Testbench::Benchmark::Error)
  end
end
