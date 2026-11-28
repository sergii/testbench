require_relative "benchmark"

module Testbench
  module FixturesComparison
    module_function

    def compare(baseline, candidate)
      a, b = [baseline, candidate].map { |result| result.fetch("environment") }
      unless baseline.dig("options", "workload") == "synthetic-persisted-setup" &&
          baseline.dig("options", "setup_strategy") == "per_example" &&
          %w[shared_graph yaml_fixtures].include?(candidate.dig("options", "setup_strategy"))
        raise Benchmark::Error, "Expected per-example setup versus shared graph or YAML fixtures"
      end
      required = %w[git_sha ruby postgres postgres_image postgres_storage postgres_data_filesystem schema_sha256 lock_sha256 db_port]
      raise Benchmark::Error, "Missing environment evidence" unless required.all? { |key| a[key] && b[key] }
      unless a["db_port"] == "55433" && a["postgres_data_filesystem"] != "tmpfs" && a["postgres_storage"].include?("volume:/var/lib/postgresql")
        raise Benchmark::Error, "Expected isolated disk database"
      end
      changed = (a.keys | b.keys).reject { |key| key == "setup_strategy" || a[key] == b[key] }
      raise Benchmark::Error, "Unexpected environment differences: #{changed.join(', ')}" unless changed.empty?
      Benchmark.compare(baseline, candidate).merge("scope" => "persisted read/update assertions; fixture setup bypasses model creation callbacks")
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: fixtures_comparison.rb BASELINE/result.json CANDIDATE/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::FixturesComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
