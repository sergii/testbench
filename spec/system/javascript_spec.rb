require "rails_helper"

RSpec.describe "Browser JavaScript", type: :system, js: true do
  before { driven_by(:selenium, using: :headless_chrome, screen_size: [1280, 900]) }

  it "loads the Importmap entrypoint and submits a Turbo form" do
    visit root_path
    expect(page).to have_css("html[data-testbench-js='ready']", visible: :all)
    click_link "New company"
    fill_in "Name", with: "JavaScript client"
    click_button "Create Company"
    expect(page).to have_content("Company created.")
    expect(page).to have_content("JavaScript client")
  end
end
