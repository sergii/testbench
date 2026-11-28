class TaskReminder < ApplicationRecord
  belongs_to :task
  validates :reminder_on, presence: true
end
