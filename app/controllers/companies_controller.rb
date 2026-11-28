class CompaniesController < ApplicationController
  before_action :set_company, only: %i[show edit update]

  def index
    @companies = Company.order(:name)
    @companies = @companies.in_industry(params[:industry]) if params[:industry].present?
  end

  def show
    @contacts = @company.contacts.order(:name)
    @deals = @company.deals.order(:title)
    @activities = @company.activities.order(created_at: :desc, id: :desc)
  end

  def new
    @company = Company.new
  end

  def create
    @company = Company.new(company_params)
    if @company.save
      redirect_to @company, status: :see_other, notice: "Company created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @company.update(company_params)
      redirect_to @company, status: :see_other, notice: "Company updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def set_company
    @company = Company.find(params[:id])
  end

  def company_params
    params.require(:company).permit(:name, :website, metadata: [:industry])
  end
end
