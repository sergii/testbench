require "spec_helper"
require_relative "../../lib/testbench/browser_comparison"

RSpec.describe "Specdrive worker reuse evidence" do
  let(:examples) { (1..3).map { |i| { "id" => "./spec/system/sample_spec.rb[1:#{i}]" } } }

  def evidence(mode, pids)
    examples.zip(pids).map do |example, pid|
      { "id" => example.fetch("id"), "driver" => "specdrive", "class" => "Specdrive::CapybaraAdapter::Driver",
        "reuse" => mode, "worker_pid" => pid, "diagnostics" => { "engine" => "jsdom31", "assets" => "bundle", "worker_started" => true } }
    end
  end

  it "requires one real process for reuse on" do
    expect(Testbench::BrowserComparison.valid_evidence?("specdrive", examples, evidence("on", [42,42,42]), reuse: "on")).to be(true)
    expect(Testbench::BrowserComparison.valid_evidence?("specdrive", examples, evidence("on", [42,43,42]), reuse: "on")).to be(false)
  end

  it "requires distinct process IDs for reuse off" do
    expect(Testbench::BrowserComparison.valid_evidence?("specdrive", examples, evidence("off", [42,43,44]), reuse: "off")).to be(true)
    expect(Testbench::BrowserComparison.valid_evidence?("specdrive", examples, evidence("off", [42,42,42]), reuse: "off")).to be(false)
  end

  it "rejects absent process identity" do
    expect(Testbench::BrowserComparison.valid_evidence?("specdrive", examples, evidence("on", [nil,nil,nil]), reuse: "on")).to be(false)
  end

  it "recognizes explicit synthetic scale" do
    expect(Testbench::BrowserComparison.expected_count("synthetic-browser", 10000)).to eq(10000)
  end
end
