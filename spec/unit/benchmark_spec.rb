require "spec_helper"
require_relative "../../lib/testbench/benchmark"

RSpec.describe Testbench::Benchmark do
  it("calculates median") { expect(described_class.statistics([3, 1, 2])["median"]).to eq(2) }
  it("interpolates percentiles") { expect(described_class.percentile([1, 3], 0.95)).to be_within(0.001).of(2.9) }
  it("handles one sample") { expect(described_class.statistics([5])["stddev"]).to eq(0) }
  it("handles empty samples") { expect(described_class.statistics([])).to eq({}) }

  def result(median: 10, seed: 42, status: "passed", environment: {})
    { "format_version" => 1, "status" => status, "workload_sha256" => "test",
      "example_count" => 100, "options" => { "workload" => "fast", "seed" => seed, "runs" => 5, "warmup" => 1 },
      "statistics" => { "median" => median }, "environment" => environment }
  end

  it "compares medians and reports environmental differences" do
    comparison = described_class.compare(result(environment: { "storage" => "disk" }), result(median: 5, environment: { "storage" => "ram" }))
    expect(comparison["speedup"]).to eq(2)
    expect(comparison["time_reduction_percent"]).to eq(50)
    expect(comparison["environment_differences"].keys).to eq(["storage"])
  end

  it "rejects mismatched seeds" do
    expect { described_class.compare(result, result(seed: 7)) }.to raise_error(described_class::Error)
  end

  it "rejects failed runs" do
    expect { described_class.compare(result, result(status: "failed")) }.to raise_error(described_class::Error)
  end

  it "rejects changed test fingerprints" do
    expect { described_class.compare(result, result.merge("workload_sha256" => "changed")) }.to raise_error(described_class::Error)
  end
  it "rejects changed example identities even when counts match" do
    expect { described_class.compare(result.merge("example_ids_sha256" => "a"), result.merge("example_ids_sha256" => "b")) }.to raise_error(described_class::Error)
  end

  it "rejects different synthetic scales" do
    first = result
    second = result
    first["options"]["examples"] = 100
    second["options"]["examples"] = 1000
    expect { described_class.compare(first, second) }.to raise_error(described_class::Error)
  end
end
