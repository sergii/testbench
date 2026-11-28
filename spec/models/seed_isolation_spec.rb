require "rails_helper"

RSpec.describe "Demo seed isolation" do
  it "does not load demo records in the test environment" do
    models = [Company, Contact, Deal, Activity, Task, Organization, User, Membership]
    before_counts = models.map(&:count)
    Rails.application.load_seed
    expect(models.map(&:count)).to eq(before_counts)
  end
end
