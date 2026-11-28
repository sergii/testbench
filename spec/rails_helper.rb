ENV["RAILS_ENV"] ||= "test"
abort("RSpec must run in the test environment") unless ENV["RAILS_ENV"] == "test"
require "spec_helper"
if ENV["TESTBENCH_RUNTIME_REPORT"]
  rails_require_started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
end
require_relative "../config/environment"
if rails_require_started
  Testbench::RuntimeProbe.rails_loaded!(Process.clock_gettime(Process::CLOCK_MONOTONIC) - rails_require_started)
end
abort("The Rails environment is running in production!") if Rails.env.production?
require "rspec/rails"
require "capybara/rspec"
require "selenium-webdriver"

if ENV["TESTBENCH_PROFILE"] == "1"
  require "test_prof"
  TestProf.configure do |config|
    config.output_dir = ENV.fetch("TESTBENCH_PROFILE_DIR")
    config.color = false
  end
end

require_relative "support/chrome_reset"
require_relative "support/tenant_context"

# Use the Rails test cost for password hashes; never change production hashing cost.
ActiveModel::SecurePassword.min_cost = true

Capybara.javascript_driver = :selenium_chrome_headless

ActiveRecord::Migration.maintain_test_schema!

RSpec.configure do |config|
  config.before(:suite) do
    connection = ActiveRecord::Base.connection
    if ENV["TESTBENCH_PARALLEL_DB"] && connection.select_value("SELECT current_database()") != ENV["TESTBENCH_PARALLEL_DB"]
      raise "Parallel worker connected to the wrong database"
    end
    tables = connection.tables - %w[schema_migrations ar_internal_metadata]
    dirty_tables = tables.select do |table|
      connection.select_value("SELECT EXISTS (SELECT 1 FROM #{connection.quote_table_name(table)})")
    end
    unless dirty_tables.empty?
      raise "Test database contains persistent records in: #{dirty_tables.sort.join(', ')}. " \
        "Use bin/setup --reset-test to rebuild only the local test database."
    end
  end

  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.include FactoryBot::Syntax::Methods
end
