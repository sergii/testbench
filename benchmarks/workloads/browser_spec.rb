require_relative "../../spec/rails_helper"
require_relative "workload_support"

raise "Use the browser benchmark runner" unless ENV["TESTBENCH_BROWSER_REPORT"]

RSpec.describe "Repeated authenticated Turbo CRM flow", type: :feature, js: true do
  SyntheticWorkload.example_count.times do |index|
    it "creates a company through Turbo for case #{index + 1}" do
      visit new_session_path
      expect(page).to have_button("Sign in")
      expect(page).to have_css("html[data-testbench-js='ready']", visible: :all)
      sign_in_browser
      name = "Benchmark customer #{index + 1}"
      expect(Company.where(organization: @membership.organization).count).to eq(0)
      click_link "New company"
      fill_in "Name", with: name
      click_button "Create Company"
      expect(page).to have_content("Company created.")
      expect(page).to have_content(name)
      expect(@membership.organization.companies.sole.name).to eq(name)
      click_button "Sign out"
      expect(page).to have_button("Sign in")
    end
  end
end
