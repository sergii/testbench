require "spec_helper"
require_relative "../../lib/testbench/browser_scale"

RSpec.describe Testbench::BrowserScale do
  let(:evidence) { (1..100).map { |i| { "id" => "case-#{i}", "worker_pid" => 42 } } }
  let(:samples) do
    [1,25,50,75,100].map do |i|
      { "ordinal" => i, "id" => "case-#{i}", "node_pid" => 42, "ruby_pid" => 7,
        "node_memory_kib" => { "VmRSS" => 100 + i, "VmHWM" => 200 + i },
        "ruby_memory_kib" => { "VmRSS" => 50 + i, "VmHWM" => 150 + i } }
    end
  end

  it "reports measured peak and quarter-window RSS" do
    result = described_class.validate_memory(100, samples, evidence)
    expect(result.fetch("node_memory_kib")).to include("peak_rss_kib" => 300, "last_rss_kib" => 200)
  end

  it "rejects missing observations" do
    expect { described_class.validate_memory(100, samples.drop(1), evidence) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects worker restarts" do
    samples.last["node_pid"] = 43
    expect { described_class.validate_memory(100, samples, evidence) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects impossible peak memory" do
    samples.last["node_memory_kib"]["VmHWM"] = 1
    expect { described_class.validate_memory(100, samples, evidence) }.to raise_error(Testbench::Benchmark::Error)
  end
end
