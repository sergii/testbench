require "rails_helper"

RSpec.describe "Audit history and reminders", type: :request do
  include ActiveJob::TestHelper
  before { sign_in_request }

  it "records a deal update via the actual endpoint" do
    deal = create(:deal)
    patch deal_path(deal), params: { deal: { stage: "won" } }
    expect(response).to redirect_to(company_path(deal.company))
    expect(deal.company.audit_events.sole.event_type).to eq("deal.stage_changed")
  end

  it "displays only the company's audit history" do
    deal = create(:deal)
    patch deal_path(deal), params: { deal: { stage: "won" } }
    get company_audit_events_path(deal.company)
    expect(response.body).to include("deal.stage_changed", "prospect to won")
  end

  it "denies access to another tenant's audit history" do
    foreign = create(:company, organization: create(:organization))
    get company_audit_events_path(foreign)
    expect(response).to have_http_status(:not_found)
  end

  it "queues a scan with the current tenant and ISO date" do
    expect { post task_reminder_run_path }.to have_enqueued_job(OverdueTaskRemindersJob).with(@membership.organization_id, Date.current.iso8601)
    expect(response).to redirect_to(companies_path)
  end

  it "does not let viewers queue reminders" do
    @membership.update!(role: :viewer)
    expect { post task_reminder_run_path }.not_to have_enqueued_job(OverdueTaskRemindersJob)
    expect(response).to have_http_status(:forbidden)
  end
end
