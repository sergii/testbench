class PipelineSummary
  STAGES = %w[prospect qualified proposal won lost].freeze

  def initialize(totals)
    @totals = totals
  end

  def open_amount_cents
    %w[prospect qualified proposal].sum { |stage| @totals.fetch(stage, 0) }
  end

  def won_amount_cents
    @totals.fetch("won", 0)
  end

  def lost_amount_cents
    @totals.fetch("lost", 0)
  end

  def total_amount_cents
    STAGES.sum { |stage| @totals.fetch(stage, 0) }
  end

  def weighted_amount_cents
    (@totals.fetch("prospect", 0) * 10 +
      @totals.fetch("qualified", 0) * 50 +
      @totals.fetch("proposal", 0) * 80 +
      won_amount_cents * 100).div(100)
  end
end
