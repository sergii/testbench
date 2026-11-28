require "rails_helper"

RSpec.describe Company do
  it "requires a name" do
    expect(build(:company, name: nil)).not_to be_valid
  end

  it "queries industry through PostgreSQL JSONB containment" do
    technology = create(:company, metadata: { industry: "Technology", size: "small" })
    create(:company, metadata: { industry: "Logistics" })
    expect(described_class.in_industry("Technology")).to contain_exactly(technology)
  end

  it "creates a complete CRM fixture through factory associations" do
    company = create(:company, :with_pipeline)
    expect([company.contacts.count, company.deals.count, company.activities.count]).to eq([3, 3, 2])
  end

  it "removes dependent records when a company is deleted" do
    company = create(:company, :with_pipeline)
    expect { company.destroy! }.to change(Contact, :count).by(-3)
      .and change(Deal, :count).by(-3).and change(Activity, :count).by(-2)
  end
end
