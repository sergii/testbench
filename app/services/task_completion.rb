class TaskCompletion
  def initialize(task:, membership:)
    @task = task
    @membership = membership
  end

  def call
    unless @membership.can_write? && @membership.organization_id == @task.company.organization_id
      raise ActiveRecord::RecordNotFound
    end

    @task.with_lock(requires_new: true) do
      if @task.pending?
        @task.update!(status: :completed, completed_at: Time.current)
        @task.company.audit_events.create!(
          organization: @membership.organization, user: @membership.user,
          event_type: "task.completed", subject_type: "Task", subject_id: @task.id,
          details: { "from" => "pending", "to" => "completed" }
        )
      end
    end
    true
  end
end
