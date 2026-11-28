require "rails_helper"

RSpec.describe "Company classification", type: :request do
  before { sign_in_request }
  let(:company) { create(:company) }

  it "adds a tag and reuses it on repeated requests" do
    2.times { post company_company_tags_path(company), params: { name: " VIP " } }
    expect(response).to redirect_to(company_path(company))
    expect(company.tags.pluck(:name)).to eq(["vip"])
    expect(@membership.organization.tags.count).to eq(1)
  end

  it "removes only the assignment" do
    tag = create(:tag)
    assignment = company.company_tags.create!(tag: tag)
    delete company_company_tag_path(company, assignment)
    expect(response).to redirect_to(company_path(company))
    expect(company.tags.reload).to be_empty
    expect(Tag.exists?(tag.id)).to be(true)
  end

  it "filters companies by a tag" do
    tag = create(:tag)
    company.update!(name: "Matching customer")
    company.company_tags.create!(tag: tag)
    other = create(:company, name: "Other customer")
    get companies_path, params: { tag_id: tag.id }
    expect(response.body).to include(company.name)
    expect(response.body).not_to include(other.name)
  end

  it "rejects tag filters from another tenant" do
    tag = create(:tag, organization: create(:organization))
    get companies_path, params: { tag_id: tag.id }
    expect(response).to have_http_status(:not_found)
  end

  it "cannot assign a tag to a foreign company" do
    foreign = create(:company, organization: create(:organization))
    post company_company_tags_path(foreign), params: { name: "intruder" }
    expect(response).to have_http_status(:not_found)
    expect(foreign.tags).to be_empty
  end

  it "creates a definition owned by the current organization" do
    post custom_field_definitions_path, params: { custom_field_definition: { key: "score", label: "Score", field_type: "integer", organization_id: create(:organization).id } }
    expect(response).to redirect_to(custom_field_definitions_path)
    expect(@membership.organization.custom_field_definitions.pluck(:key)).to eq(["score"])
  end

  it "writes typed JSON values" do
    create(:custom_field_definition, :integer, key: "score")
    create(:custom_field_definition, :boolean, key: "verified")
    patch company_custom_fields_path(company), params: { values: { score: "0", verified: "false" } }
    expect(response).to redirect_to(company_path(company))
    expect(company.reload.custom_fields).to eq("score" => 0, "verified" => false)
  end

  it "rejects unknown field keys without changing data" do
    patch company_custom_fields_path(company), params: { values: { missing: "x" } }
    expect(response).to have_http_status(422)
    expect(company.reload.custom_fields).to eq({})
  end

  it "does not accept values for a foreign company" do
    foreign = create(:company, organization: create(:organization))
    patch company_custom_fields_path(foreign), params: { values: { missing: "x" } }
    expect(response).to have_http_status(:not_found)
  end

  it "prevents viewers from adding tags or defining fields" do
    @membership.update!(role: :viewer)
    post company_company_tags_path(company), params: { name: "blocked" }
    expect(response).to have_http_status(:forbidden)
    post custom_field_definitions_path, params: { custom_field_definition: { key: "blocked", label: "Blocked", field_type: "text" } }
    expect(response).to have_http_status(:forbidden)
    expect(company.tags).to be_empty
  end
end
