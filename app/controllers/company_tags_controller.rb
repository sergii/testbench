class CompanyTagsController < ApplicationController
  before_action :set_company

  def create
    tag = current_organization.tags.find_or_initialize_by(name: params.require(:name))
    CompanyTag.transaction do
      tag.save!
      @company.company_tags.find_or_create_by!(tag: tag, organization: current_organization)
    end
    redirect_to @company, status: :see_other, notice: "Tag added."
  rescue ActiveRecord::RecordInvalid => error
    redirect_to @company, status: :see_other, alert: error.record.errors.full_messages.to_sentence
  end

  def destroy
    @company.company_tags.find(params[:id]).destroy!
    redirect_to @company, status: :see_other, notice: "Tag removed."
  end

  private

  def set_company
    @company = current_organization.companies.find(params[:company_id])
  end
end
