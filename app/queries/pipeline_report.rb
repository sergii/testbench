class PipelineReport
  def initialize(scope = Deal.all)
    @scope = scope
  end

  def summary
    PipelineSummary.new(@scope.group(:stage).sum(:amount_cents))
  end

  def counts
    @scope.group(:stage).count
  end
end
