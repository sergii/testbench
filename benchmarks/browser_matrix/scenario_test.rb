ENV["RAILS_ENV"] = "test"
require_relative "../../config/environment"
require "rails/test_help"
require "minitest/autorun"
require "json"
require_relative "scenario"

MODE = ENV.fetch("TESTBENCH_MATRIX_DRIVER")
COUNT = Integer(ENV.fetch("TESTBENCH_MATRIX_EXAMPLES"))
raise "Invalid example count" unless (1..10_000).cover?(COUNT)
raise "Invalid driver" unless %w[selenium specdrive rails-jsdom].include?(MODE)
raise "Unexpected database" unless ActiveRecord::Base.connection_db_config.database == "testbench_test"
raise "Reuse flag must not be overridden" if ENV.key?("SPECDRIVE_REUSE_WORKER") || ENV.key?("DOMSTRIDE_REUSE_WORKER")
ActiveModel::SecurePassword.min_cost = true

def verify_empty_matrix_db!
  connection = ActiveRecord::Base.connection
  dirty = (connection.tables - %w[schema_migrations ar_internal_metadata]).select do |name|
    connection.select_value("SELECT EXISTS (SELECT 1 FROM #{connection.quote_table_name(name)})")
  end
  raise "Database not empty: #{dirty.join(', ')}" unless dirty.empty?
end

verify_empty_matrix_db!

if MODE == "rails-jsdom"
  require "rails_jsdom"
  MatrixParent = RailsJsdom::TestCase
else
  require "capybara"
  require "selenium-webdriver"
  require_relative "../../spec/support/chrome_reset"
  if MODE == "specdrive"
    require "specdrive/capybara"
    Capybara.register_driver(:matrix_specdrive) do |app|
      Specdrive::CapybaraAdapter::Driver.new(app, engine: "jsdom31", runtime: "node",
        assets: "bundle", clock: "real", settling: "checkpoint", bundle_cache: "off", query_prefetch: false)
    end
  end
  MatrixParent = ActionDispatch::IntegrationTest
  MATRIX_PAGE = Capybara::Session.new(MODE == "specdrive" ? :matrix_specdrive : :selenium_chrome_headless, Rails.application)
end

class MatrixCrmTest < MatrixParent
  include BrowserMatrixScenario
  self.use_transactional_tests = true

  unless MODE == "rails-jsdom"
    def page = MATRIX_PAGE
    teardown { page.reset! }
  end

  COUNT.times do |index|
    define_method("test_crm_case_#{index + 1}") do
      exercise_crm(page, index + 1)
      row = { id: name, mode: MODE }
      case MODE
      when "specdrive"
        diagnostics = page.driver.diagnostics
        assert_equal :auto, diagnostics.fetch(:reuse_worker_mode)
        assert diagnostics.fetch(:worker_reusable)
        row[:node_pid] = diagnostics.fetch(:worker_pid)
      when "rails-jsdom"
        # Pinned upstream Bridge does not expose a PID publicly.
        process = RailsJsdom.bridge.instance_variable_get(:@process)
        assert process&.alive?
        row[:node_pid] = process.pid
      when "selenium"
        assert_kind_of Capybara::Selenium::Driver, page.driver
      end
      File.open(ENV.fetch("TESTBENCH_MATRIX_REPORT"), "a") { |file| file.puts(JSON.generate(row)) }
    end
  end
end

Minitest.after_run do
  MATRIX_PAGE.driver.quit if defined?(MATRIX_PAGE) && MODE == "specdrive"
  MATRIX_PAGE.driver.quit if defined?(MATRIX_PAGE) && MODE == "selenium"
  verify_empty_matrix_db!
end
