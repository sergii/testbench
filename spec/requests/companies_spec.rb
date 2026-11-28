require "rails_helper"

RSpec.describe "Companies" do
  before { sign_in_request }

  it "lists companies" do
    company = create(:company)
    get companies_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(company.name)
  end

  it "filters by JSONB industry" do
    match = create(:company, name: "Matching company", metadata: { industry: "Technology" })
    other = create(:company, name: "Other company", metadata: { industry: "Retail" })
    get companies_path, params: { industry: "Technology" }
    expect(response.body).to include(match.name)
    expect(response.body).not_to include(other.name)
  end

  it "creates a company" do
    expect {
      post companies_path, params: { company: { name: "New client", metadata: { industry: "Design" } } }
    }.to change(Company, :count).by(1)
    expect(response).to redirect_to(company_path(Company.find_by!(name: "New client")))
  end

  it "rejects a blank company name" do
    expect {
      post companies_path, params: { company: { name: "" } }
    }.not_to change(Company, :count)
    expect(response).to have_http_status(422)
  end

  it "renders a company with its associations" do
    company = create(:company, :with_pipeline)
    get company_path(company)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(company.contacts.first.name, company.deals.first.title, company.activities.first.body)
  end
end
