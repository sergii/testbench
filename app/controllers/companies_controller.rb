class CompaniesController < ApplicationController
  before_action :set_company, only: %i[show edit update]

  def index
    @companies = current_organization.companies.order(:name)
    @companies = @companies.in_industry(params[:industry]) if params[:industry].present?
    @tags = current_organization.tags.order(:name)
    if params[:tag_id].present?
      tag = @tags.find(params[:tag_id])
      @companies = @companies.joins(:company_tags).where(company_tags: { tag_id: tag.id })
    end
  end

  def show
    @contacts = @company.contacts.order(:name)
    @deals = @company.deals.order(:title)
    @activities = @company.activities.order(created_at: :desc, id: :desc)
  end

  def new
    @company = current_organization.companies.new
  end

  def create
    @company = current_organization.companies.new(company_params)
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
    @company = current_organization.companies.find(params[:id])
  end

  def company_params
    params.require(:company).permit(:name, :website, metadata: [:industry])
  end
end
