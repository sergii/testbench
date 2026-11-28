require "rails_helper"

RSpec.describe "CRM workflows", type: :system do
  before do
    driven_by(:rack_test)
    sign_in_browser
  end

  it "creates a company and its first contact" do
    visit root_path
    click_link "New company"
    fill_in "Name", with: "Browser client"
    fill_in "Industry", with: "Technology"
    click_button "Create Company"
    expect(page).to have_content("Company created.")

    click_link "Add contact"
    fill_in "Name", with: "Ada"
    fill_in "Email", with: "ada@example.test"
    click_button "Create contact"
    expect(page).to have_content("ada@example.test")
  end

  it "moves a deal to won" do
    deal = create(:deal)
    visit company_path(deal.company)
    select "Won", from: "Stage for #{deal.title}"
    click_button "Update stage"
    expect(page).to have_content("Deal updated.")
    expect(deal.reload).to be_won
  end
end
