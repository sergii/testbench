class CustomFieldDefinitionsController < ApplicationController
  def index
    @definitions = current_organization.custom_field_definitions.order(:key)
    @definition = current_organization.custom_field_definitions.new
  end

  def create
    @definition = current_organization.custom_field_definitions.new(params.require(:custom_field_definition).permit(:key, :label, :field_type))
    if @definition.save
      redirect_to custom_field_definitions_path, status: :see_other, notice: "Custom field created."
    else
      @definitions = current_organization.custom_field_definitions.order(:key)
      render :index, status: :unprocessable_content
    end
  end
end
