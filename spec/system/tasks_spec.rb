require "rails_helper"

RSpec.describe "Task workflows in Chrome", type: :feature, js: true do
  before { sign_in_browser }

  it "creates a task and marks it completed" do
    company = create(:company)
    visit company_path(company)
    click_link "Add task"
    fill_in "Title", with: "Prepare proposal"
    select "High", from: "Priority"
    click_button "Create task"
    expect(page).to have_content("Task created.")
    expect(page).to have_content("Prepare proposal")
    click_button "Complete task"
    expect(page).to have_content("Task completed.")
    expect(company.tasks.find_by!(title: "Prepare proposal")).to be_completed
  end

  it "navigates to the pipeline report" do
    deal = create(:deal, :won, amount_cents: 12500)
    visit company_path(deal.company)
    click_link "Pipeline report"
    expect(page).to have_content("Won revenue: $125.00")
  end
end
