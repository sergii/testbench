require "spec_helper"
require_relative "../../lib/testbench/runtime_tuning"

RSpec.describe Testbench::RuntimeTuning do
  it "changes only the selected GC heap setting" do
    env = described_class.child_env("heap_init", "candidate", "/tmp/example")
    expect(env["RUBY_GC_HEAP_0_INIT_SLOTS"]).to eq("200000")
    expect(env).not_to have_key("RUBY_GC_HEAP_GROWTH_FACTOR")
  end

  it "rejects mismatched GC evidence" do
    expect(described_class.evidence_valid?("heap_growth", "candidate", { "value" => "1.4" })).to be(false)
  end

  it "requires actual Bootsnap loading evidence" do
    expect(described_class.evidence_valid?("bootsnap", "candidate", { "value" => "1", "loaded" => false })).to be(false)
  end

  it "requires jemalloc to be mapped in the candidate" do
    expect(described_class.evidence_valid?("jemalloc", "candidate", { "value" => "/lib/libjemalloc.so.2", "jemalloc_mapped" => true }, jemalloc_path: "/lib/libjemalloc.so.2")).to be(true)
  end

  it "rejects unknown arms" do
    expect { described_class.child_env("heap_init", "unknown", "/tmp/example") }.to raise_error(ArgumentError)
  end
end
