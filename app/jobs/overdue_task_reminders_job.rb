class OverdueTaskRemindersJob < ApplicationJob
  queue_as :default
  retry_on ActiveRecord::Deadlocked, wait: 1.second, attempts: 3

  def perform(organization_id, reminder_on)
    organization = Organization.find_by(id: organization_id)
    return unless organization

    date = Date.iso8601(reminder_on)
    organization.tasks.overdue(date).find_each do |task|
      task.with_lock do
        next unless task.pending? && task.due_on < date
        task.task_reminders.create_or_find_by!(reminder_on: date)
      end
    end
  end
end
