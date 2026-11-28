require "rails_helper"

RSpec.describe "Company classification in Chrome", type: :feature, js: true do
  before { sign_in_browser }

  it "assigns and removes a tag" do
    company = create(:company)
    visit company_path(company)
    fill_in "Tag name", with: "VIP"
    click_button "Add tag"
    expect(page).to have_content("Tag added.")
    expect(company.tags.reload.pluck(:name)).to eq(["vip"])
    click_button "Remove vip"
    expect(page).to have_content("Tag removed.")
    expect(company.tags.reload).to be_empty
  end

  it "defines and fills a custom integer field" do
    company = create(:company)
    visit companies_path
    click_link "Custom field settings"
    fill_in "Field key", with: "score"
    fill_in "Field label", with: "Lead score"
    select "Integer", from: "Field type"
    click_button "Create field"
    expect(page).to have_content("Custom field created.")
    visit company_path(company)
    click_link "Edit custom fields"
    fill_in "Lead score", with: "42"
    click_button "Save custom fields"
    expect(page).to have_content("Custom fields saved.")
    expect(company.reload.custom_fields).to eq("score" => 42)
  end
end
