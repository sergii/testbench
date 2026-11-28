class DealsController < ApplicationController
  def new
    @company = current_organization.companies.find(params[:company_id])
    @deal = @company.deals.build
  end

  def create
    @company = current_organization.companies.find(params[:company_id])
    @deal = @company.deals.build(params.require(:deal).permit(:title, :amount_cents, :stage))
    if @deal.save
      redirect_to @company, status: :see_other, notice: "Deal created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    @deal = current_organization.deals.find(params[:id])
    DealStageChange.new(deal: @deal, membership: current_membership).call(params.require(:deal).fetch(:stage))
    redirect_to @deal.company, status: :see_other, notice: "Deal updated."
  rescue ActiveRecord::RecordInvalid => error
    redirect_to @deal.company, status: :see_other, alert: error.record.errors.full_messages.to_sentence
  end
end
