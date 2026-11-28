require_relative "../../spec/spec_helper"
require_relative "../../app/services/pipeline_summary"
require_relative "workload_support"

RSpec.describe "Synthetic pure Ruby workload" do
  SyntheticWorkload.example_count.times do |index|
    it "calculates pipeline amounts for case #{index + 1}" do
      amount = (index + 1) * 100
      summary = PipelineSummary.new("prospect" => amount, "qualified" => amount * 2, "won" => amount * 3)
      expect(summary.open_amount_cents).to eq(amount * 3)
      expect(summary.won_amount_cents).to eq(amount * 3)
      expect(summary.weighted_amount_cents).to eq(amount * 41 / 10)
    end
  end
end
