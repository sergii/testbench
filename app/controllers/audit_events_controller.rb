class AuditEventsController < ApplicationController
  def index
    @company = current_organization.companies.find(params[:company_id])
    @events = @company.audit_events.includes(:user).order(created_at: :desc, id: :desc).limit(100)
  end
end
