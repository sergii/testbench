require "rails_helper"

RSpec.describe "Tenant access", type: :request do
  it "redirects unauthenticated visitors" do
    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  it "rejects invalid credentials" do
    membership = create(:membership)
    post session_path, params: { email: membership.user.email, password: "wrong" }
    expect(response).to have_http_status(422)
    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  it "rejects users without memberships" do
    user = create(:user)
    post session_path, params: { email: user.email, password: "testbench-spec-password" }
    expect(response).to have_http_status(422)
  end

  it "signs out and clears access" do
    sign_in_request
    delete session_path
    expect(response).to redirect_to(new_session_path)
    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  context "as an owner" do
    before { sign_in_request }
    let(:foreign_company) { create(:company, organization: create(:organization), name: "Foreign secret company") }

    it "does not list another organization's companies" do
      own = create(:company, name: "Own visible company")
      foreign_company
      get companies_path
      expect(response.body).to include(own.name)
      expect(response.body).not_to include(foreign_company.name)
    end

    it "does not show a foreign company" do
      get company_path(foreign_company)
      expect(response).to have_http_status(:not_found)
    end

    it "does not edit a foreign company" do
      patch company_path(foreign_company), params: { company: { name: "Tampered" } }
      expect(response).to have_http_status(:not_found)
      expect(foreign_company.reload.name).to eq("Foreign secret company")
    end

    it "ignores a supplied organization ID on creation" do
      post companies_path, params: { company: { name: "Safe company", organization_id: foreign_company.organization_id } }
      expect(Company.find_by!(name: "Safe company").organization_id).to eq(@membership.organization_id)
    end

    it "cannot add a contact to a foreign company" do
      post company_contacts_path(foreign_company), params: { contact: { name: "Intruder", email: "intruder@example.test" } }
      expect(response).to have_http_status(:not_found)
      expect(foreign_company.contacts).to be_empty
    end

    it "cannot create a foreign deal" do
      post company_deals_path(foreign_company), params: { deal: { title: "Intruder", amount_cents: 100 } }
      expect(response).to have_http_status(:not_found)
      expect(foreign_company.deals).to be_empty
    end

    it "cannot update a foreign deal" do
      deal = create(:deal, company: foreign_company)
      patch deal_path(deal), params: { deal: { stage: "won" } }
      expect(response).to have_http_status(:not_found)
      expect(deal.reload).to be_prospect
    end

    it "cannot create a foreign activity" do
      post company_activities_path(foreign_company), params: { activity: { kind: "note", body: "Intruder" } }
      expect(response).to have_http_status(:not_found)
      expect(foreign_company.activities).to be_empty
    end

    it "cannot complete a foreign task" do
      task = create(:task, company: foreign_company)
      patch task_path(task), params: { task: { status: "completed" } }
      expect(response).to have_http_status(:not_found)
      expect(task.reload).to be_pending
    end

    it "does not include foreign revenue in reports" do
      create(:deal, :won, amount_cents: 10000)
      create(:deal, :won, company: foreign_company, amount_cents: 99900)
      get pipeline_report_path
      expect(response.body).to include("Won revenue: $100.00")
      expect(response.body).not_to include("$1,099.00")
    end

    it "rejects switching to an organization without membership" do
      post organization_switch_path, params: { organization_id: foreign_company.organization_id }
      expect(response).to have_http_status(:not_found)
    end

    it "allows switching to an organization with membership" do
      second = create(:membership, user: @membership.user)
      company = create(:company, organization: second.organization)
      post organization_switch_path, params: { organization_id: second.organization_id }
      expect(response).to redirect_to(root_path)
      get companies_path
      expect(response.body).to include(company.name)
    end

    it "revokes access immediately after membership deletion" do
      @membership.destroy!
      get root_path
      expect(response).to redirect_to(new_session_path)
    end
  end

  context "as a viewer" do
    before { sign_in_request(create_tenant(role: :viewer)) }

    it "can read company data" do
      company = create(:company)
      get company_path(company)
      expect(response).to have_http_status(:ok)
    end

    it "cannot create a company" do
      expect { post companies_path, params: { company: { name: "Forbidden" } } }.not_to change(Company, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "cannot change a deal stage" do
      deal = create(:deal)
      patch deal_path(deal), params: { deal: { stage: "won" } }
      expect(response).to have_http_status(:forbidden)
      expect(deal.reload).to be_prospect
    end
  end

  it "allows a member to create a company" do
    sign_in_request(create_tenant(role: :member))
    expect { post companies_path, params: { company: { name: "Member company" } } }.to change(Company, :count).by(1)
    expect(response).to have_http_status(:see_other)
  end
end
