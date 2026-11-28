ENV["RAILS_ENV"] = "test"
require_relative "../../config/environment"
require "rails/test_help"
require "minitest/autorun"
require "json"
require_relative "scenario"
require_relative "native_scenario"

MODE = ENV.fetch("TESTBENCH_MATRIX_DRIVER")
COUNT = Integer(ENV.fetch("TESTBENCH_MATRIX_EXAMPLES"))
raise "Invalid example count" unless (1..10_000).cover?(COUNT)
CSS_MATRIX = ENV["TESTBENCH_MATRIX_SUITE"] == "native-css"
allowed = CSS_MATRIX ? %w[specdrive specdrive-optimized native-real native-optimized rails-jsdom] : %w[selenium specdrive rails-jsdom]
raise "Invalid driver" unless allowed.include?(MODE)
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
elsif MODE.start_with?("native-")
  require "specdrive"
  optimized = MODE == "native-optimized"
  ENV["DOMSTRIDE_IMPORTMAP_CACHE"] = optimized ? "1" : "0"
  MATRIX_PAGE = Specdrive::Session.new(app: Rails.application, engine: "jsdom31", runtime: "node",
    assets: "bundle", bundle_cache: "off", clock: optimized ? "virtual" : "real",
    settling: optimized ? "tracked" : "checkpoint", wait_strategy: optimized ? "observer" : "poll")
  MatrixParent = ActionDispatch::IntegrationTest
else
  require "capybara"
  require "selenium-webdriver"
  require_relative "../../spec/support/chrome_reset"
  if %w[specdrive specdrive-optimized].include?(MODE)
    optimized = MODE == "specdrive-optimized"
    ENV["DOMSTRIDE_IMPORTMAP_CACHE"] = optimized ? "1" : "0"
    require "specdrive/capybara"
    Capybara.register_driver(:matrix_specdrive) do |app|
      Specdrive::CapybaraAdapter::Driver.new(app, engine: "jsdom31", runtime: "node",
        assets: "bundle", clock: "real", settling: "checkpoint", bundle_cache: "off", query_prefetch: optimized)
    end
  end
  MatrixParent = ActionDispatch::IntegrationTest
  MATRIX_PAGE = Capybara::Session.new(%w[specdrive specdrive-optimized].include?(MODE) ? :matrix_specdrive : :selenium_chrome_headless, Rails.application)
end

class MatrixCrmTest < MatrixParent
  include BrowserMatrixScenario
  include NativeCrmScenario
  self.use_transactional_tests = true

  unless MODE == "rails-jsdom"
    def page = MATRIX_PAGE
    teardown { MODE.start_with?("native-") ? page.reset_document! : page.reset! }
  end

  COUNT.times do |index|
    define_method("test_crm_case_#{index + 1}") do
      if CSS_MATRIX
        exercise_native_crm(NativeMatrixPage.new(page, MODE), index + 1)
      else
        exercise_crm(page, index + 1)
      end
      row = { id: name, mode: MODE }
      case MODE
      when "specdrive", "specdrive-optimized"
        diagnostics = page.driver.diagnostics
        assert_equal :auto, diagnostics.fetch(:reuse_worker_mode)
        assert diagnostics.fetch(:worker_reusable)
        assert_equal MODE == "specdrive-optimized", diagnostics.fetch(:query_prefetch)
        row[:importmap_cache] = ENV.fetch("DOMSTRIDE_IMPORTMAP_CACHE")
        row[:node_pid] = diagnostics.fetch(:worker_pid)
      when "native-real", "native-optimized"
        assert_kind_of Specdrive::Session, page
        expected_clock = MODE == "native-optimized" ? "virtual" : "real"
        assert_equal expected_clock, page.settings.fetch(:clock)
        assert_equal "bundle", page.settings.fetch(:assets)
        row[:node_pid] = page.worker_pid
        row[:settings] = page.settings
        row[:importmap_cache] = ENV.fetch("DOMSTRIDE_IMPORTMAP_CACHE")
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
  MATRIX_PAGE.driver.quit if defined?(MATRIX_PAGE) && %w[specdrive specdrive-optimized].include?(MODE)
  MATRIX_PAGE.driver.quit if defined?(MATRIX_PAGE) && MODE == "selenium"
  MATRIX_PAGE.close if defined?(MATRIX_PAGE) && MODE.start_with?("native-")
  verify_empty_matrix_db!
end
