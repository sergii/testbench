require "rails_helper"

RSpec.describe OverdueTaskRemindersJob do
  let(:organization) { create(:organization) }
  let(:company) { create(:company, organization: organization) }
  let(:date) { Date.new(2026, 11, 28) }

  def scan(day = date)
    described_class.perform_now(organization.id, day.iso8601)
  end

  it "creates a reminder for an overdue pending task" do
    task = create(:task, company: company, due_on: date - 1)
    scan
    expect(task.task_reminders.sole.reminder_on).to eq(date)
  end

  it "does not remind completed tasks" do
    task = create(:task, :completed, company: company, due_on: date - 1)
    scan
    expect(task.task_reminders).to be_empty
  end

  it "does not remind tasks due today" do
    task = create(:task, company: company, due_on: date)
    scan
    expect(task.task_reminders).to be_empty
  end

  it "does not remind future tasks" do
    task = create(:task, company: company, due_on: date + 1)
    scan
    expect(task.task_reminders).to be_empty
  end

  it "does not cross tenant boundaries" do
    foreign = create(:task, due_on: date - 1)
    scan
    expect(foreign.task_reminders).to be_empty
  end

  it "is idempotent on the same day" do
    task = create(:task, company: company, due_on: date - 1)
    2.times { scan }
    expect(task.task_reminders.count).to eq(1)
  end

  it "can create another reminder on the next day" do
    task = create(:task, company: company, due_on: date - 1)
    scan
    scan(date + 1)
    expect(task.task_reminders.pluck(:reminder_on)).to contain_exactly(date, date + 1)
  end

  it "ignores a removed organization" do
    expect { described_class.perform_now(-1, date.iso8601) }.not_to change(TaskReminder, :count)
  end

  it "enforces unique task/date pairs in the database" do
    task = create(:task, company: company, due_on: date - 1)
    scan
    expect do
      TaskReminder.transaction(requires_new: true) { task.task_reminders.create!(reminder_on: date) }
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
