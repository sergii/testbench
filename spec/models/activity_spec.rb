require "rails_helper"

RSpec.describe Activity do
  it "requires a nonempty body" do
    expect(build(:activity, body: "")).not_to be_valid
  end

  it "persists a call activity" do
    expect(create(:activity, kind: :call).reload).to be_call
  end
end
