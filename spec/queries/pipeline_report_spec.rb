require "rails_helper"

RSpec.describe PipelineReport do
  it "aggregates open amounts across companies" do
    create(:deal, amount_cents: 100)
    create(:deal, stage: :proposal, amount_cents: 300)
    create(:deal, :won, amount_cents: 500)
    expect(described_class.new(Deal.all).summary.open_amount_cents).to eq(400)
  end

  it "honors a company-scoped query" do
    company = create(:company)
    create(:deal, :won, company: company, amount_cents: 800)
    create(:deal, :won, amount_cents: 900)
    expect(described_class.new(company.deals).summary.won_amount_cents).to eq(800)
  end

  it "groups deal counts by stage" do
    create_list(:deal, 3)
    create(:deal, :won)
    expect(described_class.new(Deal.all).counts).to eq("prospect" => 3, "won" => 1)
  end
end
