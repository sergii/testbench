require_relative "boot"
require "rails/all"

Bundler.require(*Rails.groups)

module Testbench
  class Application < Rails::Application
    config.load_defaults 8.1
    # Private documents must be served through the authenticated CRM controller.
    config.active_storage.draw_routes = false
    config.generators do |g|
      g.test_framework :rspec
      g.fixture_replacement :factory_bot, dir: "spec/factories"
    end
  end
end
