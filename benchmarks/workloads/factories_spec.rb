require_relative "../../spec/rails_helper"
require_relative "workload_support"

RSpec.describe "Synthetic FactoryBot graph workload", type: :model do
  SyntheticWorkload.example_count.times do |index|
    it "creates and reads a tenant CRM graph for case #{index + 1}" do
      membership = create(:membership, :owner)
      company = create(:company, :with_pipeline, organization: membership.organization)
      create_list(:task, 2, company: company)
      expect(company.contacts.count).to eq(3)
      expect(company.deals.count).to eq(3)
      expect(company.activities.count).to eq(2)
      expect(company.tasks.count).to eq(2)
      expect(membership.organization.companies.sole).to eq(company)
    end
  end
end
