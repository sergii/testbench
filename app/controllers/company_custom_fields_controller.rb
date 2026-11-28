class CompanyCustomFieldsController < ApplicationController
  before_action :set_company

  def edit
  end

  def update
    raw = params.fetch(:values, ActionController::Parameters.new)
    raise CustomFieldInput::Invalid, "Invalid field input" unless raw.is_a?(ActionController::Parameters)

    @company.update!(custom_fields: CustomFieldInput.new(@definitions).parse(raw.to_unsafe_h))
    redirect_to @company, status: :see_other, notice: "Custom fields saved."
  rescue CustomFieldInput::Invalid, ActiveRecord::RecordInvalid => error
    flash.now[:alert] = error.message
    render :edit, status: :unprocessable_content
  end

  private

  def set_company
    @company = current_organization.companies.find(params[:company_id])
    @definitions = current_organization.custom_field_definitions.order(:key)
  end
end
