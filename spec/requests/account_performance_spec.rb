require "rails_helper"

RSpec.describe "Account performance", type: :request do
  before { sign_in_request }

  it "renders an organization-scoped report" do
    company = create(:company, name: "Visible customer")
    create(:deal, :won, company: company, amount_cents: 2500)
    create(:company, name: "Private customer", organization: create(:organization))
    get account_performance_report_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Visible customer", "$25.00")
    expect(response.body).not_to include("Private customer")
  end

  it "allows viewers to read the report" do
    @membership.update!(role: :viewer)
    get account_performance_report_path
    expect(response).to have_http_status(:ok)
  end
end
