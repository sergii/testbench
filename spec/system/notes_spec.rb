require "rails_helper"

RSpec.describe "Notes in Chrome", type: :feature, js: true do
  before { sign_in_browser }

  it "creates a note and adds a comment" do
    company = create(:company)
    visit company_path(company)
    click_link "Notes and documents"
    fill_in "Note body", with: "Customer prefers email"
    click_button "Create note"
    expect(page).to have_content("Note created.")
    fill_in "Comment", with: "Confirmed"
    click_button "Add comment"
    expect(page).to have_content("Comment added.")
    expect(page).to have_content("Confirmed")
  end

  it "uploads a synthetic document" do
    company = create(:company)
    visit company_notes_path(company)
    fill_in "Note body", with: "Customer document"
    attach_file "Document", Rails.root.join("spec/fixtures/files/customer-note.txt")
    click_button "Create note"
    expect(page).to have_content("Note created.")
    expect(page).to have_link("Download customer-note.txt")
    expect(company.notes.sole.document).to be_attached
  end
end
