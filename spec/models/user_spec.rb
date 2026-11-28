require "rails_helper"

RSpec.describe User do
  it("requires a name") { expect(build(:user, name: nil)).not_to be_valid }
  it("requires an email") { expect(build(:user, email: nil)).not_to be_valid }
  it("rejects malformed email") { expect(build(:user, email: "bad")).not_to be_valid }
  it("requires a password") { expect(build(:user, password: nil)).not_to be_valid }
  it("normalizes email") { expect(build(:user, email: " USER@EXAMPLE.TEST ").email).to eq("user@example.test") }

  it "rejects case-insensitive duplicates" do
    user = create(:user)
    expect(build(:user, email: user.email.upcase)).not_to be_valid
  end

  it "authenticates with the correct password" do
    user = create(:user)
    expect(user.authenticate("testbench-spec-password")).to eq(user)
  end

  it "rejects the wrong password" do
    expect(create(:user).authenticate("wrong-password")).to be(false)
  end

  it "stores a hash instead of plaintext" do
    user = create(:user).reload
    expect(user.password_digest).not_to eq("testbench-spec-password")
    expect(user.password_digest).to start_with("$2")
  end
end
