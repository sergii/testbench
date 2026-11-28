require "rails_helper"

RSpec.describe "Audit history in Chrome", type: :feature, js: true do
  before { sign_in_browser }

  it "shows the transition after updating a deal" do
    deal = create(:deal)
    visit company_path(deal.company)
    select "Won", from: "Stage for #{deal.title}"
    click_button "Update stage"
    expect(page).to have_content("Deal updated.")
    click_link "Audit history"
    expect(page).to have_content("deal.stage_changed")
    expect(page).to have_content("prospect to won")
  end
end
