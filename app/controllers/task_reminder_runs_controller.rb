class TaskReminderRunsController < ApplicationController
  def create
    OverdueTaskRemindersJob.perform_later(current_organization.id, Date.current.iso8601)
    redirect_to companies_path, status: :see_other, notice: "Reminder scan queued."
  end
end
