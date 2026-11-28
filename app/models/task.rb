class Task < ApplicationRecord
  belongs_to :company
  has_many :task_reminders, dependent: :destroy
  enum :priority, { low: "low", normal: "normal", high: "high" }, validate: true
  enum :status, { pending: "pending", completed: "completed" }, validate: true
  validates :title, :due_on, presence: true
  validates :completed_at, presence: true, if: :completed?
  validates :completed_at, absence: true, if: :pending?

  scope :overdue, ->(date = Date.current) { pending.where("due_on < ?", date) }

  def complete!
    with_lock do
      update!(status: :completed, completed_at: Time.current) if pending?
    end
  end
end
