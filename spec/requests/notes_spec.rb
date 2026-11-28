require "rails_helper"

RSpec.describe "CRM notes", type: :request do
  before { sign_in_request }
  let(:company) { create(:company) }

  it "creates a company note" do
    post company_notes_path(company), params: { note: { body: "Customer prefers email" } }
    expect(response).to redirect_to(company_notes_path(company))
    note = company.notes.sole
    expect(note.notable).to eq(company)
    expect(note.user).to eq(@membership.user)
  end

  it "creates a deal note" do
    deal = create(:deal, company: company)
    post company_notes_path(company), params: { note: { body: "Proposal ready", deal_id: deal.id } }
    expect(company.notes.sole.notable).to eq(deal)
  end

  it "rejects a deal ID from another company" do
    foreign_deal = create(:deal)
    post company_notes_path(company), params: { note: { body: "Bad target", deal_id: foreign_deal.id } }
    expect(response).to have_http_status(:not_found)
    expect(company.notes).to be_empty
  end

  it "rejects blank notes" do
    post company_notes_path(company), params: { note: { body: "" } }
    expect(response).to have_http_status(422)
    expect(company.notes).to be_empty
  end

  it "adds a comment" do
    note = create(:note, company: company)
    post company_note_comments_path(company, note), params: { comment: { body: "Agreed" } }
    expect(response).to redirect_to(company_notes_path(company))
    expect(note.comments.sole.user).to eq(@membership.user)
  end

  it "removes a note" do
    note = create(:note, company: company)
    delete company_note_path(company, note)
    expect(response).to redirect_to(company_notes_path(company))
    expect(Note.exists?(note.id)).to be(false)
  end

  it "does not show another organization's notes" do
    foreign = create(:company, organization: create(:organization))
    get company_notes_path(foreign)
    expect(response).to have_http_status(:not_found)
  end

  it "does not allow commenting on a mismatched note ID" do
    foreign = create(:note, company: create(:company, organization: create(:organization)))
    post company_note_comments_path(company, foreign), params: { comment: { body: "Bad comment" } }
    expect(response).to have_http_status(:not_found)
    expect(foreign.comments).to be_empty
  end

  it "does not allow a viewer to write" do
    @membership.update!(role: :viewer)
    post company_notes_path(company), params: { note: { body: "Forbidden" } }
    expect(response).to have_http_status(:forbidden)
  end
end
