require "rails_helper"

RSpec.describe CustomFieldDefinition do
  it("requires a label") { expect(build(:custom_field_definition, label: nil)).not_to be_valid }
  it("rejects unsupported types") { expect(build(:custom_field_definition, field_type: "date")).not_to be_valid }
  it("rejects malformed keys") { expect(build(:custom_field_definition, key: "not a key")).not_to be_valid }
  it("normalizes keys") { expect(build(:custom_field_definition, key: " SCORE ").key).to eq("score") }

  it "rejects duplicate keys in one organization" do
    definition = create(:custom_field_definition)
    expect(build(:custom_field_definition, key: definition.key, organization: definition.organization)).not_to be_valid
  end

  it "allows identical keys across organizations" do
    definition = create(:custom_field_definition)
    expect(create(:custom_field_definition, key: definition.key).organization_id).not_to eq(definition.organization_id)
  end

  it "rejects a type change" do
    definition = create(:custom_field_definition)
    expect(definition.update(field_type: "integer")).to be(false)
  end

  it "rejects a key change" do
    definition = create(:custom_field_definition)
    expect(definition.update(key: "new_key")).to be(false)
  end

  it "allows label changes" do
    definition = create(:custom_field_definition)
    expect(definition.update(label: "New label")).to be(true)
  end

  it "preserves typed values in PostgreSQL" do
    company = create(:company)
    create(:custom_field_definition, :integer, organization: company.organization, key: "score")
    create(:custom_field_definition, :boolean, organization: company.organization, key: "verified")
    company.update!(custom_fields: { "score" => 0, "verified" => false })
    expect(company.reload.custom_fields).to eq("score" => 0, "verified" => false)
  end

  it "rejects fields defined only in another organization" do
    definition = create(:custom_field_definition)
    company = create(:company)
    expect(company.update(custom_fields: { definition.key => "test" })).to be(false)
  end

  it "rejects values with the wrong JSON type" do
    company = create(:company)
    create(:custom_field_definition, :integer, organization: company.organization, key: "score")
    expect(company.update(custom_fields: { "score" => "3" })).to be(false)
  end

  it "rejects a non-object JSON value" do
    company = create(:company)
    expect(company.update(custom_fields: [])).to be(false)
  end

  it "queries typed values by JSONB containment" do
    organization = create(:organization)
    create(:custom_field_definition, :integer, organization: organization, key: "score")
    matching = create(:company, organization: organization, custom_fields: { "score" => 10 })
    create(:company, organization: organization, custom_fields: { "score" => 20 })
    expect(organization.companies.with_custom_field("score", 10)).to contain_exactly(matching)
  end
end
