require "rails_helper"

RSpec.describe "CRM interactions" do
  before { sign_in_request }

  let(:company) { create(:company) }

  it "creates a contact for a company" do
    post company_contacts_path(company), params: { contact: { name: "Ada", email: "ada@example.test" } }
    expect(response).to redirect_to(company_path(company))
    expect(company.contacts.find_by!(name: "Ada").email).to eq("ada@example.test")
  end

  it "creates a deal" do
    post company_deals_path(company), params: { deal: { title: "Renewal", amount_cents: 5000, stage: "proposal" } }
    expect(response).to redirect_to(company_path(company))
    expect(company.deals.find_by!(title: "Renewal")).to be_proposal
  end

  it "updates a deal stage" do
    deal = create(:deal, company: company)
    patch deal_path(deal), params: { deal: { stage: "won" } }
    expect(response).to redirect_to(company_path(company))
    expect(deal.reload).to be_won
  end

  it "records an activity" do
    post company_activities_path(company), params: { activity: { kind: "meeting", body: "Discussed renewal" } }
    expect(response).to redirect_to(company_path(company))
    expect(company.activities.last.body).to eq("Discussed renewal")
  end
end
