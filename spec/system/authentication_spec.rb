require "rails_helper"

RSpec.describe "Authentication in Chrome", type: :feature, js: true do
  it "signs in and out" do
    sign_in_browser
    expect(page).to have_content(@membership.organization.name)
    click_button "Sign out"
    expect(page).to have_current_path(new_session_path)
    visit root_path
    expect(page).to have_content("Sign in")
  end

  it "switches between two organizations without leaking companies" do
    first = create_tenant
    first_company = create(:company, name: "First tenant company")
    second = create(:membership, user: first.user)
    second_company = create(:company, organization: second.organization, name: "Second tenant company")
    sign_in_browser(first)
    expect(page).to have_content(first_company.name)
    expect(page).to have_no_content(second_company.name)
    select second.organization.name, from: "Organization"
    click_button "Switch"
    expect(page).to have_content("Organization switched.")
    expect(page).to have_content(second_company.name)
    expect(page).to have_no_content(first_company.name)
  end
end
