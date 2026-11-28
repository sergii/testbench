require_relative "../../spec/rails_helper"
require_relative "workload_support"

RSpec.describe "Synthetic PostgreSQL records workload", type: :model do
  SyntheticWorkload.example_count.times do |index|
    it "persists, queries and updates CRM records for case #{index + 1}" do
      organization = Organization.create!(name: "Lab #{index}", slug: "lab-#{index}")
      company = organization.companies.create!(name: "Customer #{index}", metadata: { industry: "Technology" })
      deal = company.deals.create!(title: "Proposal", amount_cents: (index + 1) * 100, stage: :prospect)
      expect(organization.companies.in_industry("Technology").sole).to eq(company)
      deal.update!(stage: :won)
      expect(organization.deals.where(stage: :won).sum(:amount_cents)).to eq((index + 1) * 100)
    end
  end
end
