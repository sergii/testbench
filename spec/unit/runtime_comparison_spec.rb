require "spec_helper"
require_relative "../../lib/testbench/runtime_comparison"

RSpec.describe Testbench::RuntimeComparison do
  def result(mode, median: 10)
    env = %w[git_sha ruby ruby_platform os lock_sha256 schema_sha256].to_h { |key| [key, "same"] }
    env["requested_yjit"] = mode
    { "format_version" => 1, "status" => "passed", "example_count" => 100, "workload_sha256" => "same", "example_ids_sha256" => "ids",
      "options" => { "workload" => "synthetic-db", "yjit" => mode },
      "statistics" => { "median" => median }, "environment" => env,
      "samples" => [{ "runtime" => { "yjit_enabled" => mode == "on" } }],
      "runtime_statistics" => { "allocated_objects" => { "median" => 1000 } } }
  end

  it "compares actual runtime modes" do
    comparison = described_class.compare(result("off"), result("on", median: 5))
    expect(comparison["speedup"]).to eq(2)
    expect(comparison.dig("runtime_medians", "allocated_objects", "candidate")).to eq(1000)
  end

  it "rejects misleading runtime evidence" do
    candidate = result("on")
    candidate["samples"].first["runtime"]["yjit_enabled"] = false
    expect { described_class.compare(result("off"), candidate) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects unrelated environment changes" do
    candidate = result("on")
    candidate["environment"]["ruby"] = "different"
    expect { described_class.compare(result("off"), candidate) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "does not treat missing RSS as zero" do
    expect(described_class.compare(result("off"), result("on")).dig("runtime_medians", "peak_rss_kib", "candidate")).to be_nil
  end
end
