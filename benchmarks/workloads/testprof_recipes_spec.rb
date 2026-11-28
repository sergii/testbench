require_relative "../../spec/rails_helper"
require_relative "workload_support"
require "test_prof/recipes/rspec/let_it_be"
require "test_prof/recipes/rspec/factory_default"

strategy = ENV.fetch("TESTBENCH_RECIPE_STRATEGY")
raise ArgumentError, "Unsupported recipe strategy" unless %w[let_per_example let_it_be explicit_associations factory_default].include?(strategy)
unless ENV["TESTBENCH_EXPERIMENT_DB"] == "1" && ENV["TESTBENCH_DB_PORT"] == "55433" &&
    ENV.fetch("COMPOSE_PROJECT_NAME", "").start_with?("testbench-storage-recipes-")
  raise "Use bin/benchmark-recipes for an isolated database"
end

RSpec.describe "TestProf recipes", type: :model do
  if %w[let_per_example let_it_be].include?(strategy)
    if strategy == "let_it_be"
      let_it_be(:account, refind: true) { FactoryBot.create(:company) }
      let_it_be(:proposal, refind: true) { FactoryBot.create(:deal, company: account) }
    else
      let(:account) { FactoryBot.create(:company) }
      let(:proposal) { FactoryBot.create(:deal, company: account) }
    end
  end

  SyntheticWorkload.example_count.times do |index|
    it "exercises a persisted graph for case #{index + 1}" do
      if %w[let_per_example let_it_be].include?(strategy)
        expect(proposal.reload).to be_prospect
        expect(account.deals.sole.id).to eq(proposal.id)
        proposal.update!(stage: :won)
        expect(account.deals.where(stage: :won).sum(:amount_cents)).to eq(100_000)
      else
        company = FactoryBot.create(:company)
        if strategy == "factory_default"
          FactoryBot.set_factory_default(:company, company)
          deals = FactoryBot.create_list(:deal, 3)
          tasks = FactoryBot.create_list(:task, 2)
        else
          deals = FactoryBot.create_list(:deal, 3, company: company)
          tasks = FactoryBot.create_list(:task, 2, company: company)
        end
        expect(deals.map(&:company_id).uniq).to eq([company.id])
        expect(tasks.map(&:company_id).uniq).to eq([company.id])
        expect(company.deals.count).to eq(3)
        expect(company.tasks.count).to eq(2)
        expect(Company.count).to eq(1)
      end
    end
  end
end
