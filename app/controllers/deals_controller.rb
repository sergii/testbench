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
    if @deal.update(params.require(:deal).permit(:stage))
      redirect_to @deal.company, status: :see_other, notice: "Deal updated."
    else
      redirect_to @deal.company, status: :see_other, alert: @deal.errors.full_messages.to_sentence
    end
  end
end
