class CommentsController < ApplicationController
  def create
    company = current_organization.companies.find(params[:company_id])
    note = company.notes.find(params[:note_id])
    comment = note.comments.build(body: params.require(:comment).permit(:body)[:body], user: current_user)
    if comment.save
      redirect_to company_notes_path(company), status: :see_other, notice: "Comment added."
    else
      redirect_to company_notes_path(company), status: :see_other, alert: comment.errors.full_messages.to_sentence
    end
  end
end
