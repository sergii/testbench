require "rails_helper"

RSpec.describe Tag do
  it("requires a name") { expect(build(:tag, name: "")).not_to be_valid }
  it("normalizes names") { expect(build(:tag, name: " VIP ").name).to eq("vip") }
  it("limits name length") { expect(build(:tag, name: "a" * 61)).not_to be_valid }

  it "rejects duplicates within the organization" do
    tag = create(:tag)
    expect(build(:tag, organization: tag.organization, name: tag.name.upcase)).not_to be_valid
  end

  it "allows the same tag in different organizations" do
    tag = create(:tag)
    expect(create(:tag, name: tag.name).organization_id).not_to eq(tag.organization_id)
  end

  it "removes assignments without deleting companies" do
    tag = create(:tag)
    company = create(:company, organization: tag.organization)
    company.company_tags.create!(tag: tag)
    tag.destroy!
    expect(company.reload.tags).to be_empty
    expect(Company.exists?(company.id)).to be(true)
  end
end
