require "rails_helper"
require "turnip/capybara"

RSpec.configure do |config|
  config.raise_error_for_unimplemented_steps = true
  config.include Rails.application.routes.url_helpers, turnip: true
  config.before(:each, turnip: true) do
    expect(Capybara.current_driver).to eq(:selenium_chrome_headless)
    sign_in_browser unless RSpec.current_example.metadata[:unauthenticated]
  end
end

Dir.glob(File.join(__dir__, "steps", "**", "*_steps.rb")).sort.each { |file| require file }
