require "rails_helper"

RSpec.describe "Transactional CRM audit" do
  let(:membership) { create(:membership) }
  let(:company) { create(:company, organization: membership.organization) }
  let(:deal) { create(:deal, company: company) }
  let(:task) { create(:task, company: company) }

  it "records a stage transition and actor" do
    DealStageChange.new(deal: deal, membership: membership).call("won")
    event = company.audit_events.sole
    expect(deal.reload).to be_won
    expect(event.user).to eq(membership.user)
    expect(event.details).to eq("from" => "prospect", "to" => "won")
    expect(event.subject_id).to eq(deal.id)
  end

  it "does not audit unchanged stages" do
    expect { DealStageChange.new(deal: deal, membership: membership).call("prospect") }.not_to change(AuditEvent, :count)
  end

  it "does not audit invalid stages" do
    expect { DealStageChange.new(deal: deal, membership: membership).call("invalid") }.to raise_error(ActiveRecord::RecordInvalid)
    expect(company.audit_events).to be_empty
    expect(deal.reload).to be_prospect
  end

  it "rolls back the stage when auditing fails" do
    # Use a savepoint so the deliberately rescued failure rolls back inside the example transaction.
    allow_any_instance_of(AuditEvent).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(AuditEvent.new))
    expect do
      Deal.transaction(requires_new: true) { DealStageChange.new(deal: deal, membership: membership).call("won") }
    end.to raise_error(ActiveRecord::RecordInvalid)
    expect(deal.reload).to be_prospect
  end

  it "rejects another tenant's membership" do
    expect { DealStageChange.new(deal: deal, membership: create(:membership)).call("won") }.to raise_error(ActiveRecord::RecordNotFound)
    expect(deal.reload).to be_prospect
  end

  it "rejects a viewer" do
    membership.update!(role: :viewer)
    expect { DealStageChange.new(deal: deal, membership: membership).call("won") }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "records task completion" do
    TaskCompletion.new(task: task, membership: membership).call
    expect(task.reload).to be_completed
    event = company.audit_events.sole
    expect(event.event_type).to eq("task.completed")
    expect(event.subject_id).to eq(task.id)
  end

  it "does not duplicate task completion audits on retry" do
    service = TaskCompletion.new(task: task, membership: membership)
    2.times { service.call }
    expect(company.audit_events.count).to eq(1)
  end

  it "rejects completion by another tenant" do
    expect { TaskCompletion.new(task: task, membership: create(:membership)).call }.to raise_error(ActiveRecord::RecordNotFound)
    expect(task.reload).to be_pending
  end
end
