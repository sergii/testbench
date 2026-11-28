require "spec_helper"
require_relative "../../app/services/pipeline_summary"

RSpec.describe PipelineSummary do
  subject(:summary) { described_class.new(totals) }
  let(:totals) { { "prospect" => 100, "qualified" => 200, "proposal" => 300, "won" => 400, "lost" => 500 } }

  it("sums open stages") { expect(summary.open_amount_cents).to eq(600) }
  it("returns won revenue") { expect(summary.won_amount_cents).to eq(400) }
  it("returns lost revenue") { expect(summary.lost_amount_cents).to eq(500) }
  it("sums all known stages") { expect(summary.total_amount_cents).to eq(1500) }
  it("calculates weighted cents using integer arithmetic") { expect(summary.weighted_amount_cents).to eq(750) }

  context "with no deals" do
    let(:totals) { {} }
    it("has no open amount") { expect(summary.open_amount_cents).to eq(0) }
    it("has no total") { expect(summary.total_amount_cents).to eq(0) }
    it("has no weighted amount") { expect(summary.weighted_amount_cents).to eq(0) }
  end

  context "with fractional weighted cents" do
    let(:totals) { { "prospect" => 19 } }
    it("rounds down to whole cents") { expect(summary.weighted_amount_cents).to eq(1) }
  end
end
