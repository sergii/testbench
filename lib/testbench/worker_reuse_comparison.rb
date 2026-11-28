require_relative "browser_comparison"

module Testbench
  module WorkerReuseComparison
    module_function

    def compare(baseline, candidate)
      a, b = [baseline, candidate].map { |r| r.fetch("environment") }
      unless [baseline, candidate].all? { |r| r.dig("options", "browser_driver") == "specdrive" } &&
          [baseline.dig("options", "browser_reuse"), candidate.dig("options", "browser_reuse")] == %w[off on]
        raise Benchmark::Error, "Expected Specdrive worker reuse off versus on"
      end
      required = %w[git_sha ruby postgres postgres_image postgres_storage schema_sha256 lock_sha256 browser_lock_sha256 specdrive_commit node_version npm_version]
      raise Benchmark::Error, "Missing environment evidence" unless required.all? { |k| a[k] && b[k] }
      changes = (a.keys | b.keys).reject { |k| k == "browser_reuse" || a[k] == b[k] }
      raise Benchmark::Error, "Unexpected environment differences: #{changes.join(', ')}" unless changes.empty?
      [baseline, candidate].each do |r|
        unless r.dig("options", "browser_reuse") == r.dig("environment", "browser_reuse") &&
            r["example_count"] == BrowserComparison.expected_count(r.dig("options", "workload"), r.dig("options", "examples")) &&
            r.fetch("samples", []).any? && r["samples"].all? { |s| s["browser_evidence_valid"] == true }
          raise Benchmark::Error, "Missing validated worker PID and full workload evidence"
        end
      end
      Benchmark.compare(baseline, candidate).merge("scope" => "same Specdrive engine, persistent Node process versus process-per-example")
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: worker_reuse_comparison.rb OFF/result.json ON/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::WorkerReuseComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
