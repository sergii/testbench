require_relative "../../spec/rails_helper"
require_relative "workload_support"

strategy = ENV.fetch("TESTBENCH_FACTORY_STRATEGY", "create")
raise ArgumentError, "Unsupported factory strategy" unless %w[create build build_stubbed].include?(strategy)

RSpec.describe "Synthetic read-only factory strategy workload", type: :model do
  SyntheticWorkload.example_count.times do |index|
    it "evaluates a CRM graph for case #{index + 1}" do
      organization = FactoryBot.public_send(strategy, :organization)
      company = FactoryBot.public_send(strategy, :company, organization: organization)
      deal = FactoryBot.public_send(strategy, :deal, company: company, amount_cents: (index + 1) * 100, stage: :proposal)
      task = FactoryBot.public_send(strategy, :task, company: company)

      # These assertions intentionally require neither queries nor persisted IDs.
      expect(deal.company).to equal(company)
      expect(task.company).to equal(company)
      expect(company.organization).to equal(organization)
      expect(deal).to be_proposal
      expect(task).to be_pending
      summary = PipelineSummary.new(deal.stage => deal.amount_cents)
      expect(summary.weighted_amount_cents).to eq((index + 1) * 80)
    end
  end
end
