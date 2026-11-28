require "rails_helper"

# Feature specs and Turnip share the selected Capybara JavaScript driver.
RSpec.describe "CRM in headless Chrome", type: :feature, js: true do
  before do
    expect(Capybara.current_driver).to eq(TestbenchBrowser.selected)
    sign_in_browser
  end

  it "loads the Importmap entrypoint and submits a Turbo form" do
    visit root_path
    expect(page).to have_css("html[data-testbench-js='ready']", visible: :all)
    click_link "New company"
    fill_in "Name", with: "JavaScript client"
    click_button "Create Company"
    expect(page).to have_content("Company created.")
    expect(page).to have_content("JavaScript client")
  end

  it "creates a contact through the company page" do
    company = create(:company)
    visit company_path(company)
    click_link "Add contact"
    fill_in "Name", with: "Ada Lovelace"
    fill_in "Email", with: "ada@example.test"
    click_button "Create contact"
    expect(page).to have_content("Contact created.")
    expect(page).to have_content("ada@example.test")
    expect(company.contacts.find_by!(email: "ada@example.test").name).to eq("Ada Lovelace")
  end

  it "shows server-side validation for a duplicate contact" do
    contact = create(:contact)
    visit company_path(contact.company)
    click_link "Add contact"
    fill_in "Name", with: "Duplicate"
    fill_in "Email", with: contact.email
    click_button "Create contact"
    expect(page).to have_content("Email has already been taken")
    expect(contact.company.contacts.count).to eq(1)
  end

  it "filters companies by PostgreSQL JSONB metadata" do
    create(:company, name: "Software Client", metadata: { industry: "Technology" })
    create(:company, name: "Retail Client", metadata: { industry: "Retail" })
    visit root_path
    expect(page).to have_content("Retail Client")
    fill_in "Industry", with: "Technology"
    click_button "Filter"
    expect(page).to have_current_path(companies_path, ignore_query: true)
    expect(page).to have_content("Software Client")
    expect(page).to have_no_content("Retail Client")
  end

  it "creates a deal and moves it to won" do
    company = create(:company)
    visit company_path(company)
    click_link "Add deal"
    fill_in "Title", with: "Annual renewal"
    fill_in "Amount in cents", with: "120000"
    select "Proposal", from: "Stage"
    click_button "Create deal"
    expect(page).to have_content("Deal created.")
    select "Won", from: "Stage for Annual renewal"
    click_button "Update stage"
    expect(page).to have_content("Deal updated.")
    expect(company.deals.find_by!(title: "Annual renewal")).to be_won
  end

  it "records a meeting and displays it in the activity timeline" do
    company = create(:company)
    visit company_path(company)
    click_link "Record activity"
    select "Meeting", from: "Kind"
    fill_in "Body", with: "Discussed next quarter renewal"
    click_button "Record activity"
    expect(page).to have_content("Activity recorded.")
    expect(page).to have_content("Discussed next quarter renewal")
    expect(company.activities.find_by!(body: "Discussed next quarter renewal")).to be_meeting
  end
end
