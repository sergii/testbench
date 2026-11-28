require "rails_helper"

RSpec.describe "Tasks" do
  before { sign_in_request }

  let(:company) { create(:company) }

  it "renders the task form" do
    get new_company_task_path(company)
    expect(response).to have_http_status(:ok)
  end

  it "creates a task" do
    expect {
      post company_tasks_path(company), params: { task: { title: "Call customer", due_on: "2027-01-01", priority: "high" } }
    }.to change(Task, :count).by(1)
    expect(response).to redirect_to(company_path(company))
    expect(company.tasks.last).to be_high
  end

  it "rejects a missing title" do
    post company_tasks_path(company), params: { task: { title: "", due_on: "2027-01-01" } }
    expect(response).to have_http_status(422)
    expect(company.tasks).to be_empty
  end

  it "completes a task" do
    task = create(:task, company: company)
    patch task_path(task), params: { task: { status: "completed" } }
    expect(response).to redirect_to(company_path(company))
    expect(task.reload).to be_completed
  end

  it "rejects unsupported state transitions" do
    task = create(:task, :completed, company: company)
    patch task_path(task), params: { task: { status: "pending" } }
    expect(response).to have_http_status(422)
    expect(task.reload).to be_completed
  end

  it "renders a report using database aggregates" do
    create(:deal, :won, amount_cents: 12500)
    get pipeline_report_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Won revenue:", "$125.00")
  end
end
