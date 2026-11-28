require_relative "../../spec/rails_helper"
require_relative "workload_support"

strategy = ENV.fetch("TESTBENCH_SETUP_STRATEGY", "per_example")
raise ArgumentError, "Unsupported persisted setup strategy" unless %w[per_example shared_graph yaml_fixtures].include?(strategy)
unless ENV["TESTBENCH_EXPERIMENT_DB"] == "1" && ENV["TESTBENCH_DB_PORT"] == "55433" &&
    ENV.fetch("COMPOSE_PROJECT_NAME", "").start_with?("testbench-storage-fixtures-")
  raise "Persisted setup workloads require the isolated bin/benchmark-fixtures database"
end

RSpec.describe "Synthetic persisted CRM setup", type: :model do
  # All arms exercise the same queries and updates on an equivalent persisted graph.
  def make_graph
    organization = FactoryBot.create(:organization)
    company = FactoryBot.create(:company, organization: organization)
    FactoryBot.create(:deal, company: company, stage: :prospect, amount_cents: 100_000)
    FactoryBot.create(:task, company: company, status: :pending, due_on: Date.new(2027, 1, 1))
    organization.id
  end

  before(:context) do
    case strategy
    when "shared_graph"
      @shared_organization_id = Organization.transaction { make_graph }
    when "yaml_fixtures"
      # FixtureSet loading is intentionally outside the example transactions.
      ActiveRecord::FixtureSet.reset_cache
      ActiveRecord::FixtureSet.create_fixtures(
        Rails.root.join("benchmarks/fixtures").to_s,
        %w[organizations companies deals tasks]
      )
      @shared_organization_id = 810001
    end
  end

  after(:context) do
    # Delete only the graph created for this isolated experiment.
    if @shared_organization_id
      Organization.find_by(id: @shared_organization_id)&.destroy!
    end
    ActiveRecord::FixtureSet.reset_cache if strategy == "yaml_fixtures"
  end

  SyntheticWorkload.example_count.times do |index|
    it "queries and mutates a persisted CRM graph for case #{index + 1}" do
      organization_id = strategy == "per_example" ? make_graph : @shared_organization_id
      organization = Organization.find(organization_id)
      company = organization.companies.sole
      deal = company.deals.sole
      task = company.tasks.sole

      # These invariants detect state leaked from any earlier example.
      expect(deal).to be_prospect
      expect(deal.amount_cents).to eq(100_000)
      expect(task).to be_pending
      expect(task.completed_at).to be_nil

      deal.update!(stage: :won)
      task.complete!
      expect(organization.deals.where(stage: :won).sum(:amount_cents)).to eq(100_000)
      expect(task.reload).to be_completed
      expect(organization.tasks.pending.count).to eq(0)
    end
  end
end
