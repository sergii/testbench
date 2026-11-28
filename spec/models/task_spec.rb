require "rails_helper"

RSpec.describe Task do
  it("requires a title") { expect(build(:task, title: nil)).not_to be_valid }
  it("requires a due date") { expect(build(:task, due_on: nil)).not_to be_valid }
  it("rejects invalid priority") { expect(build(:task, priority: "urgent")).not_to be_valid }
  it("rejects invalid status") { expect(build(:task, status: "unknown")).not_to be_valid }
  it("requires a completion timestamp when completed") { expect(build(:task, status: :completed)).not_to be_valid }
  it("forbids a completion timestamp when pending") { expect(build(:task, completed_at: Time.current)).not_to be_valid }

  it "completes a pending task under a row lock" do
    task = create(:task)
    task.complete!
    expect(task.reload).to be_completed
    expect(task.completed_at).to be_present
  end

  it "does not change the completion timestamp on retry" do
    task = create(:task, :completed, completed_at: 1.day.ago)
    timestamp = task.reload.completed_at
    task.complete!
    expect(task.reload.completed_at).to eq(timestamp)
  end

  it "returns overdue pending tasks only" do
    date = Date.new(2026, 11, 28)
    overdue = create(:task, due_on: date - 1)
    create(:task, due_on: date)
    create(:task, due_on: date + 1)
    create(:task, :completed, due_on: date - 1)
    expect(described_class.overdue(date)).to contain_exactly(overdue)
  end

  it "deletes tasks with the company" do
    task = create(:task)
    expect { task.company.destroy! }.to change(described_class, :count).by(-1)
  end
end
