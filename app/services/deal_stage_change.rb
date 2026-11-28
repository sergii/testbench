class DealStageChange
  def initialize(deal:, membership:)
    @deal = deal
    @membership = membership
  end

  def call(stage)
    authorize!
    @deal.with_lock(requires_new: true) do
      previous = @deal.stage
      @deal.update!(stage: stage)
      if @deal.saved_change_to_stage?
        @deal.company.audit_events.create!(
          organization: @membership.organization, user: @membership.user,
          event_type: "deal.stage_changed", subject_type: "Deal", subject_id: @deal.id,
          details: { "from" => previous, "to" => @deal.stage }
        )
      end
    end
    true
  end

  private

  def authorize!
    unless @membership.can_write? && @membership.organization_id == @deal.company.organization_id
      raise ActiveRecord::RecordNotFound
    end
  end
end
