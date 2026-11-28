class NotesController < ApplicationController
  before_action :set_company

  def index
    load_notes
    @note = @company.notes.build
  end

  def create
    permitted = params.require(:note).permit(:body, :deal_id)
    notable = permitted[:deal_id].present? ? @company.deals.find(permitted[:deal_id]) : @company
    @note = @company.notes.build(body: permitted[:body], organization: current_organization, user: current_user, notable: notable)
    upload = params.dig(:note, :document)
    if upload.present?
      return head :unprocessable_content unless upload.is_a?(ActionDispatch::Http::UploadedFile)
      @note.document.attach(upload)
    end
    if @note.save
      redirect_to company_notes_path(@company), status: :see_other, notice: "Note created."
    else
      load_notes
      render :index, status: :unprocessable_content
    end
  end

  def destroy
    @company.notes.find(params[:id]).destroy!
    redirect_to company_notes_path(@company), status: :see_other, notice: "Note removed."
  end

  private

  def set_company
    @company = current_organization.companies.find(params[:company_id])
  end

  def load_notes
    @notes = @company.notes.includes(:user, :notable, comments: :user).with_attached_document.order(created_at: :desc, id: :desc)
  end
end
