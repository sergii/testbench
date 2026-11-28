class ActivitiesController < ApplicationController
  before_action :set_company

  def new
    @activity = @company.activities.build
  end

  def create
    @activity = @company.activities.build(params.require(:activity).permit(:kind, :body))
    if @activity.save
      redirect_to @company, status: :see_other, notice: "Activity recorded."
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  def set_company
    @company = current_organization.companies.find(params[:company_id])
  end
end
