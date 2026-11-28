require "rails_helper"

RSpec.describe Organization do
  it("requires a name") { expect(build(:organization, name: nil)).not_to be_valid }
  it("requires a slug") { expect(build(:organization, slug: nil)).not_to be_valid }
  it("rejects malformed slugs") { expect(build(:organization, slug: "invalid slug")).not_to be_valid }
  it("normalizes slugs") { expect(build(:organization, slug: " My-Org ").slug).to eq("my-org") }

  it "rejects duplicate slugs" do
    organization = create(:organization)
    expect(build(:organization, slug: organization.slug.upcase)).not_to be_valid
  end

  it "finds users through memberships" do
    membership = create(:membership)
    expect(membership.organization.users).to contain_exactly(membership.user)
  end

  it "finds deals through its companies only" do
    organization = create(:organization)
    company = create(:company, organization: organization)
    deal = create(:deal, company: company)
    create(:deal)
    expect(organization.deals).to contain_exactly(deal)
  end

  it "removes associated companies and memberships but preserves users" do
    membership = create(:membership)
    company = create(:company, :with_pipeline, organization: membership.organization)
    membership.organization.destroy!
    expect(Company.exists?(company.id)).to be(false)
    expect(Membership.exists?(membership.id)).to be(false)
    expect(User.exists?(membership.user_id)).to be(true)
  end
end
