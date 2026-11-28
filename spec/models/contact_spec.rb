require "rails_helper"

RSpec.describe Contact do
  it "rejects an invalid email" do
    expect(build(:contact, email: "bad")).not_to be_valid
  end

  it "rejects duplicate emails within the same company" do
    contact = create(:contact)
    expect(build(:contact, company: contact.company, email: contact.email)).not_to be_valid
  end

  it "allows the same email in different companies" do
    contact = create(:contact)
    expect(build(:contact, email: contact.email)).to be_valid
  end
end
