class ContactsController < ApplicationController
  before_action :set_company

  def new
    @contact = @company.contacts.build
  end

  def create
    @contact = @company.contacts.build(params.require(:contact).permit(:name, :email, :phone))
    if @contact.save
      redirect_to @company, status: :see_other, notice: "Contact created."
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  def set_company
    @company = current_organization.companies.find(params[:company_id])
  end
end
