require "spec_helper"
require_relative "../../lib/testbench/query_prefetch_comparison"

RSpec.describe Testbench::QueryPrefetchComparison do
  def rows(mode, counts)
    counts.map do |count|
      { "query_prefetch" => mode, "reuse" => "on", "diagnostics" => {
        "query_prefetch" => mode == "on", "profile" => {
          "commands" => { "find_handles" => { "count" => count }, "node_action.visible" => { "count" => count } },
          "bytes_sent" => count * 10, "bytes_received" => count * 20, "importmap_hits" => 0, "importmap_misses" => 0 } } }
    end
  end
  it "records the last cumulative IPC snapshot" do
    expect(described_class.evidence("on", rows("on", [2,4,6]))).to include("ipc_calls" => 12, "find_calls" => 6, "visibility_calls" => 6)
  end
  it "rejects different actual driver configuration" do
    data = rows("on", [2])
    data.first["diagnostics"]["query_prefetch"] = false
    expect(described_class.evidence("on", data)).to be_nil
  end
  it "rejects counter resets" do
    expect(described_class.evidence("off", rows("off", [4,2]))).to be_nil
  end
  it "rejects an active Importmap cache" do
    data = rows("on", [2])
    data.first["diagnostics"]["profile"]["importmap_hits"] = 1
    expect(described_class.evidence("on", data)).to be_nil
  end
end
