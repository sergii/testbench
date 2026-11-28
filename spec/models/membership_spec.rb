require "rails_helper"

RSpec.describe Membership do
  it("rejects invalid roles") { expect(build(:membership, role: "unknown")).not_to be_valid }
  it("allows owners to write") { expect(build(:membership, :owner)).to be_can_write }
  it("allows members to write") { expect(build(:membership)).to be_can_write }
  it("prevents viewers from writing") { expect(build(:membership, :viewer)).not_to be_can_write }

  it "rejects duplicate organization membership" do
    membership = create(:membership)
    expect(build(:membership, user: membership.user, organization: membership.organization)).not_to be_valid
  end

  it "allows a user to belong to multiple organizations" do
    membership = create(:membership)
    second = create(:membership, user: membership.user)
    expect(membership.user.organizations).to contain_exactly(membership.organization, second.organization)
  end
end
