class NoteDocumentsController < ApplicationController
  def show
    company = current_organization.companies.find(params[:company_id])
    note = company.notes.find(params[:note_id])
    return head :not_found unless note.document.attached?

    blob = note.document.blob
    response.headers["Cache-Control"] = "private, no-store"
    send_data blob.download, filename: blob.filename.to_s, type: "application/octet-stream", disposition: "attachment"
  end
end
