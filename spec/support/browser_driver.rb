require "json"

module TestbenchBrowser
  module_function

  def selected
    mode = ENV.fetch("TESTBENCH_BROWSER_DRIVER", "selenium")
    case mode
    when "selenium" then :selenium_chrome_headless
    when "specdrive" then :specdrive
    else raise ArgumentError, "Unknown browser driver: #{mode}"
    end
  end

  def configure!
    if ENV["TESTBENCH_BROWSER_REPORT"]
      require "specdrive/capybara"
      reuse = ENV.fetch("TESTBENCH_BROWSER_REUSE", "off")
      raise "Invalid worker reuse mode" unless %w[off on default].include?(reuse)
      if reuse == "default"
        raise "Default gate must not have reuse overrides" if ENV.key?("SPECDRIVE_REUSE_WORKER") || ENV.key?("DOMSTRIDE_REUSE_WORKER")
      else
        ENV["SPECDRIVE_REUSE_WORKER"] = reuse == "on" ? "1" : "0"
      end
      # Register the same adapter as the canonical driver with explicit options.
      Capybara.register_driver(:specdrive) do |app|
        Specdrive::CapybaraAdapter::Driver.new(app, engine: "jsdom31", runtime: "node",
          assets: "bundle", clock: "real", settling: "checkpoint", query_prefetch: false, bundle_cache: "off")
      end
    elsif selected == :specdrive
      raise "Specdrive requires the isolated browser experiment"
    end
    Capybara.javascript_driver = selected
  end

  def record!(example)
    expected = selected
    actual = Capybara.current_driver
    raise "Unexpected browser driver: #{actual}; expected #{expected}" unless actual == expected
    driver = Capybara.current_session.driver
    expected_class = expected == :specdrive ? Specdrive::CapybaraAdapter::Driver : Capybara::Selenium::Driver
    raise "Unexpected driver implementation" unless driver.is_a?(expected_class)
    details = { "id" => example.id, "driver" => actual.to_s, "class" => driver.class.name }
    if expected == :specdrive
      diagnostics = driver.diagnostics.transform_keys(&:to_s)
      details["diagnostics"] = diagnostics
      details["worker_pid"] = driver.worker.worker_pid
      details["reuse"] = ENV.fetch("TESTBENCH_BROWSER_REUSE", "off")
      unless diagnostics["engine"] == "jsdom31" && diagnostics["assets"] == "bundle" && diagnostics["worker_started"]
        raise "Unexpected Specdrive runtime evidence"
      end
    end
    File.open(ENV.fetch("TESTBENCH_BROWSER_REPORT"), "a") { |file| file.puts(JSON.generate(details)) }
  end
end

TestbenchBrowser.configure!

RSpec.configure do |config|
  config.after(:each) do |example|
    if ENV["TESTBENCH_BROWSER_REPORT"] && (example.metadata[:js] || example.metadata[:turnip])
      TestbenchBrowser.record!(example)
    end
  end
end
