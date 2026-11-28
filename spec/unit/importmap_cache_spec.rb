require "spec_helper"
require_relative "../../lib/testbench/importmap_cache_comparison"

RSpec.describe Testbench::ImportmapCacheComparison do
  def rows(mode, counters)
    counters.map do |hits, misses|
      { "importmap_cache" => mode, "reuse" => "on",
        "diagnostics" => { "profile" => { "importmap_hits" => hits, "importmap_misses" => misses } } }
    end
  end

  it "uses cumulative counters instead of summing snapshots" do
    expect(described_class.evidence("on", rows("on", [[1,2],[3,3],[5,4]]))).to include("hits" => 5, "misses" => 4)
  end

  it "accepts an enabled cache with misses but no hits" do
    expect(described_class.evidence("on", rows("on", [[0,2],[0,3]]))).to include("hit_rate" => 0.0)
  end

  it "rejects missing activation evidence" do
    expect(described_class.evidence("on", rows("on", [[0,0]]))).to be_nil
  end

  it "requires zero counters for disabled cache" do
    expect(described_class.evidence("off", rows("off", [[0,0]]))).to include("hits" => 0, "misses" => 0)
    expect(described_class.evidence("off", rows("off", [[1,0]]))).to be_nil
  end

  it "rejects counter resets and mismatched modes" do
    expect(described_class.evidence("on", rows("on", [[3,2],[1,2]]))).to be_nil
    expect(described_class.evidence("off", rows("on", [[0,0]]))).to be_nil
  end
end
