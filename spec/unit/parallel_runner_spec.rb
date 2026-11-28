require "spec_helper"
require_relative "../../lib/testbench/parallel_runner"

RSpec.describe Testbench::ParallelRunner do
  let(:ids) { (1..9).map { |i| "./spec/models/company_spec.rb[1:#{i}]" } }

  it "partitions each ID exactly once" do
    shards = described_class.partition(ids, 4)
    expect(shards.flatten.sort).to eq(ids.sort)
    expect(shards.map(&:size)).to eq([3, 2, 2, 2])
  end

  it "rejects duplicate IDs" do
    expect { described_class.partition(ids + [ids.first], 2) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "groups IDs into RSpec selectors" do
    expect(described_class.selectors(ids.first(2))).to eq(["./spec/models/company_spec.rb[1:1,1:2]"])
  end

  it "rejects unexpected paths" do
    expect { described_class.selectors(["/tmp/unknown.rb[1:1]"]) }.to raise_error(Testbench::Benchmark::Error)
  end

  def report(ids)
    { "examples" => ids.map { |id| { "id" => id, "status" => "passed" } },
      "summary" => { "example_count" => ids.size, "failure_count" => 0, "pending_count" => 0 } }
  end

  it "verifies complete results" do
    expect(described_class.verify_reports(ids, [report(ids.first(4)), report(ids.drop(4))])).to be(true)
  end

  it "rejects duplicate or missing results" do
    expect { described_class.verify_reports(ids, [report(ids.first(4)), report(ids.first(5))]) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects skipped examples" do
    bad = report(ids)
    bad["examples"][0]["status"] = "pending"
    expect { described_class.verify_reports(ids, [bad]) }.to raise_error(Testbench::Benchmark::Error)
  end
end
