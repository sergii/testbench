require "rails_helper"

RSpec.describe "Private documents", type: :request do
  before { sign_in_request }
  let(:company) { create(:company) }

  def upload_document
    file = fixture_file_upload(Rails.root.join("spec/fixtures/files/customer-note.txt"), "text/plain")
    post company_notes_path(company), params: { note: { body: "Document", document: file } }
    expect(response).to redirect_to(company_notes_path(company))
    company.notes.sole
  end

  it "uploads and downloads actual file bytes" do
    note = upload_document
    get company_note_document_path(company, note)
    expect(response).to have_http_status(:ok)
    expect(response.body).to eq("Synthetic customer document for TestBench.\n")
    expect(response.headers["Content-Disposition"]).to include("attachment", "customer-note.txt")
  end

  it "prevents unauthenticated downloads" do
    note = upload_document
    delete session_path
    get company_note_document_path(company, note)
    expect(response).to redirect_to(new_session_path)
  end

  it "prevents downloads with another tenant's membership" do
    note = upload_document
    sign_in_request(create_tenant)
    get company_note_document_path(company, note)
    expect(response).to have_http_status(:not_found)
  end

  it "allows viewers to download but disables public ActiveStorage routes" do
    note = upload_document
    @membership.update!(role: :viewer)
    get company_note_document_path(company, note)
    expect(response).to have_http_status(:ok)
    expect(Rails.application.routes.url_helpers.respond_to?(:rails_blob_path)).to be(false)
  end

  it "returns not found for notes without documents" do
    note = create(:note, company: company)
    get company_note_document_path(company, note)
    expect(response).to have_http_status(:not_found)
  end
end
