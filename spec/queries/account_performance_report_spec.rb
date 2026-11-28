require "rails_helper"

RSpec.describe AccountPerformanceReport do
  let(:organization) { create(:organization) }
  let(:company) { create(:company, organization: organization) }
  subject(:report) { described_class.new(organization) }

  it "includes accounts without deals or tasks" do
    company
    row = report.rows.sole
    expect([row.deal_count, row.won_cents, row.pending_tasks]).to eq([0, 0, 0])
  end

  it "does not multiply totals when joining several tasks and deals" do
    create(:deal, :won, company: company, amount_cents: 100)
    create(:deal, :won, company: company, amount_cents: 200)
    create_list(:task, 3, company: company)
    row = report.rows.sole
    expect([row.deal_count, row.won_cents, row.pending_tasks]).to eq([2, 300, 3])
  end

  it "counts all deals but sums only won revenue" do
    create(:deal, :won, company: company, amount_cents: 100)
    create(:deal, company: company, amount_cents: 900)
    expect([report.rows.sole.deal_count, report.rows.sole.won_cents]).to eq([2, 100])
  end

  it "excludes completed tasks" do
    create(:task, company: company)
    create(:task, :completed, company: company)
    expect(report.rows.sole.pending_tasks).to eq(1)
  end

  it "does not include another tenant" do
    company
    create(:deal, :won)
    expect(report.rows.map(&:id)).to eq([company.id])
  end

  it "sorts by won revenue descending" do
    create(:deal, :won, company: company, amount_cents: 100)
    second = create(:company, organization: organization)
    create(:deal, :won, company: second, amount_cents: 200)
    expect(report.rows.map(&:id)).to eq([second.id, company.id])
  end
end
