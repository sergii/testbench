require_relative "benchmark" unless defined?(Testbench::Benchmark)

module Testbench
  module BrowserComparison
    MODES = %w[selenium specdrive].freeze
    EXPECTED = { "selenium" => 15, "gherkin" => 11 }.freeze
    module_function

    def expected_count(workload, examples = nil)
      workload == "synthetic-browser" ? Integer(examples) : EXPECTED.fetch(workload)
    end

    def valid_evidence?(mode, examples, evidence, reuse: nil)
      return false unless MODES.include?(mode) && evidence.is_a?(Array)
      expected_driver = mode == "selenium" ? "selenium_chrome_headless" : "specdrive"
      expected_class = mode == "selenium" ? "Capybara::Selenium::Driver" : "Specdrive::CapybaraAdapter::Driver"
      ids = examples.map { |e| e.fetch("id") }.sort
      valid = evidence.map { |e| e.fetch("id") }.sort == ids && ids.any? && ids.uniq.size == ids.size &&
        evidence.all? do |row|
          row["driver"] == expected_driver && row["class"] == expected_class &&
            (mode == "selenium" || (row.dig("diagnostics", "engine") == "jsdom31" &&
              row.dig("diagnostics", "assets") == "bundle" && row.dig("diagnostics", "worker_started") == true))
        end
      return false unless valid
      return true if reuse.nil?
      return false unless mode == "specdrive" && %w[off on].include?(reuse)
      pids = evidence.map { |row| row["worker_pid"] }
      evidence.all? { |row| row["reuse"] == reuse } &&
        pids.all? { |pid| pid.is_a?(Integer) && pid.positive? } &&
        pids.uniq.size == (reuse == "on" ? 1 : ids.size)
    end

    def compare(baseline, candidate)
      a, b = [baseline, candidate].map { |result| result.fetch("environment") }
      unless [baseline.dig("options", "browser_driver"), candidate.dig("options", "browser_driver")] == MODES
        raise Benchmark::Error, "Expected Selenium versus Specdrive"
      end
      required = %w[git_sha ruby postgres postgres_image postgres_storage schema_sha256 lock_sha256 browser_lock_sha256 specdrive_commit node_version npm_version browser]
      raise Benchmark::Error, "Missing browser experiment environment evidence" unless required.all? { |k| a[k] && b[k] }
      changed = (a.keys | b.keys).reject { |k| k == "browser_driver" || a[k] == b[k] }
      raise Benchmark::Error, "Unexpected environment differences: #{changed.join(', ')}" unless changed.empty?
      [baseline, candidate].each do |result|
        mode = result.dig("options", "browser_driver")
        unless result.dig("environment", "browser_driver") == mode &&
          result["example_count"] == expected_count(result.dig("options", "workload"), result.dig("options", "examples")) &&
          result.fetch("samples", []).any? &&
          result["samples"].all? { |s| s["browser_evidence_valid"] == true }
          raise Benchmark::Error, "Missing successful full-suite browser evidence"
        end
      end
      Benchmark.compare(baseline, candidate).merge("scope" => "same CRM scenarios; DOM/Rack versus real Chromium/HTTP, not full browser equivalence")
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: browser_comparison.rb SELENIUM/result.json SPECDRIVE/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::BrowserComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
