require "json"

module TestbenchBrowser
  module_function

  def selected
    mode = ENV.fetch("TESTBENCH_BROWSER_DRIVER", "selenium")
    case mode
    when "selenium" then :selenium_chrome_headless
    when "specdrive" then :specdrive
    when "ladybird" then :ladybird
    when "lightpanda" then :lightpanda
    when "moli", "moli-layout", "moli-realtime" then mode.tr("-", "_").to_sym
    else raise ArgumentError, "Unknown browser driver: #{mode}"
    end
  end

  def remote_engine
    case selected
    when :ladybird then "ladybird"
    when :lightpanda then "lightpanda"
    when :moli, :moli_layout, :moli_realtime then "moli"
    end
  end

  def configure!
    if ENV.key?("TESTBENCH_CAPYBARA_PORT")
      worker = ENV.fetch("TESTBENCH_PARALLEL_DB", "")[/\Atestbench_parallel_([1-9]|1[0-6])\z/, 1]
      port = Integer(ENV.fetch("TESTBENCH_CAPYBARA_PORT"), 10)
      unless worker && ENV["TESTBENCH_EXPERIMENT_DB"] == "1" && ENV["TESTBENCH_DB_PORT"] == "55433" &&
          ENV.fetch("COMPOSE_PROJECT_NAME", "").start_with?("testbench-storage-parallel-") && port == 19000 + worker.to_i
        raise ArgumentError, "Invalid isolated Capybara worker port"
      end
      Capybara.server_host = "127.0.0.1"
      Capybara.server_port = port
    end
    if remote_engine
      require "uri"
      default_url = remote_engine == "ladybird" ? ENV.fetch("LADYBIRD_WEBDRIVER_URL", "http://127.0.0.1:4444") : "http://127.0.0.1:9222"
      uri = URI.parse(ENV.fetch("TESTBENCH_WEBDRIVER_URL", default_url))
      unless uri.scheme == "http" && %w[127.0.0.1 localhost].include?(uri.host) && uri.userinfo.nil?
        raise ArgumentError, "Experimental WebDriver must use a local HTTP endpoint"
      end
      Capybara.register_driver(selected) do |app|
        # Lightpanda upstream documents accepting Chrome options; do not infer identity from requested capabilities.
        caps = if remote_engine == "ladybird"
          Selenium::WebDriver::Remote::Capabilities.new(browser_name: "ladybird", "ladybird:headless" => true)
        elsif remote_engine == "lightpanda"
          Selenium::WebDriver::Chrome::Options.new
        else
          Selenium::WebDriver::Remote::Capabilities.new
        end
        Capybara::Selenium::Driver.new(app, browser: :remote, url: uri.to_s, capabilities: caps)
      end
    elsif ENV["TESTBENCH_BROWSER_REPORT"]
      require "specdrive/capybara"
      reuse = ENV.fetch("TESTBENCH_BROWSER_REUSE", "off")
      raise "Invalid worker reuse mode" unless %w[off on].include?(reuse)
      ENV["SPECDRIVE_REUSE_WORKER"] = reuse == "on" ? "1" : "0"
      cache = ENV["TESTBENCH_BROWSER_IMPORTMAP_CACHE"]
      if cache
        raise "Importmap cache experiment requires persistent Specdrive" unless selected == :specdrive && reuse == "on" && %w[off on].include?(cache)
        # The pinned worker reads the legacy name directly.
        ENV["DOMSTRIDE_IMPORTMAP_CACHE"] = cache == "on" ? "1" : "0"
      end
      prefetch = ENV["TESTBENCH_BROWSER_QUERY_PREFETCH"]
      if prefetch
        raise "Prefetch experiment requires persistent Specdrive without Importmap cache" unless selected == :specdrive && reuse == "on" && cache.nil? && %w[off on].include?(prefetch)
        ENV["DOMSTRIDE_IMPORTMAP_CACHE"] = "0"
      end
      # Register the same adapter as the canonical driver with explicit options.
      Capybara.register_driver(:specdrive) do |app|
        Specdrive::CapybaraAdapter::Driver.new(app, engine: "jsdom31", runtime: "node",
          assets: "bundle", clock: "real", settling: "checkpoint", query_prefetch: prefetch == "on", bundle_cache: "off", profile: !cache.nil? || !prefetch.nil?)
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
    if remote_engine
      caps = driver.browser.capabilities
      raise "Unexpected browser identity: #{caps.browser_name}" unless caps.browser_name.to_s.downcase == remote_engine
      details["browser_name"] = caps.browser_name
      details["browser_version"] = caps.browser_version
      raise "Missing browser version" if caps.browser_version.to_s.empty?
    elsif expected == :selenium_chrome_headless
      caps = driver.browser.capabilities
      raise "Unexpected browser identity: #{caps.browser_name}" unless caps.browser_name.to_s.downcase == "chrome"
      details["browser_name"] = caps.browser_name
      details["browser_version"] = caps.browser_version
      raise "Missing browser version" if caps.browser_version.to_s.empty?
    elsif expected == :specdrive
      diagnostics = driver.diagnostics.transform_keys(&:to_s)
      details["diagnostics"] = diagnostics
      details["worker_pid"] = driver.worker.worker_pid
      details["reuse"] = ENV.fetch("TESTBENCH_BROWSER_REUSE", "off")
      details["importmap_cache"] = ENV["TESTBENCH_BROWSER_IMPORTMAP_CACHE"] if ENV["TESTBENCH_BROWSER_IMPORTMAP_CACHE"]
      details["query_prefetch"] = ENV["TESTBENCH_BROWSER_QUERY_PREFETCH"] if ENV["TESTBENCH_BROWSER_QUERY_PREFETCH"]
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
