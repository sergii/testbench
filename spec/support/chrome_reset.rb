# Capybara 3.40 sends a wildcard origin that Chrome 158 rejects.
# Use the generic Capybara reset, which clears cookies and web storage
# before navigating away. The CRM is a single-origin application.
require "capybara/selenium/driver"

module TestbenchChromeReset
  def reset!
    return unless @browser

    switch_to_window(window_handles.first)
    window_handles.drop(1).each { |handle| close_window(handle) }
    Capybara::Selenium::Driver.instance_method(:reset!).bind_call(self)
  end
end

if Capybara::VERSION == "3.40.0"
  Capybara::Selenium::Driver::ChromeDriver.prepend(TestbenchChromeReset)
end
