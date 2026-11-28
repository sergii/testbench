require_relative "../../spec/rails_helper"
require_relative "workload_support"

RSpec.describe "Synthetic authenticated request workload", type: :request do
  SyntheticWorkload.example_count.times do |index|
    it "signs in, creates and reads an account for case #{index + 1}" do
      sign_in_request
      post companies_path, params: { company: { name: "Synthetic customer #{index}" } }
      company = @membership.organization.companies.sole
      expect(response).to redirect_to(company_path(company))
      get company_path(company)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(company.name)
    end
  end
end
