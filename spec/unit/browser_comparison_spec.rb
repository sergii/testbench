require "spec_helper"
require_relative "../../lib/testbench/browser_comparison"

RSpec.describe Testbench::BrowserComparison do
  let(:examples) { [{ "id" => "./spec/system/test_spec.rb[1:1]" }] }
  let(:evidence) { [{ "id" => examples.first["id"], "driver" => "specdrive", "class" => "Specdrive::CapybaraAdapter::Driver",
    "diagnostics" => { "engine" => "jsdom31", "assets" => "bundle", "worker_started" => true } }] }

  it "accepts actual matching driver evidence" do
    expect(described_class.valid_evidence?("specdrive", examples, evidence)).to be(true)
  end

  it "rejects a fallback browser" do
    evidence.first["driver"] = "selenium_chrome_headless"
    expect(described_class.valid_evidence?("specdrive", examples, evidence)).to be(false)
  end

  it "rejects missing or duplicate evidence" do
    expect(described_class.valid_evidence?("specdrive", examples, [])).to be(false)
    expect(described_class.valid_evidence?("specdrive", examples, evidence * 2)).to be(false)
  end

  it "rejects a driver that never started" do
    evidence.first["diagnostics"]["worker_started"] = false
    expect(described_class.valid_evidence?("specdrive", examples, evidence)).to be(false)
  end
end
