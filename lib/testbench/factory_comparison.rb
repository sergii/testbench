require_relative "benchmark"

module Testbench
  module FactoryComparison
    module_function

    def compare(baseline, candidate)
      a, b = [baseline, candidate].map { |r| r.fetch("environment") }
      unless baseline.dig("options", "workload") == "synthetic-factory-strategies" &&
          baseline.dig("options", "factory_strategy") == "create" &&
          %w[build build_stubbed].include?(candidate.dig("options", "factory_strategy"))
        raise Benchmark::Error, "Expected create versus build or build_stubbed"
      end
      required = %w[git_sha ruby postgres postgres_image postgres_storage schema_sha256 lock_sha256]
      unless required.all? { |key| a[key] && b[key] }
        raise Benchmark::Error, "Missing environment evidence"
      end
      changed = (a.keys | b.keys).reject { |key| key == "factory_strategy" || a[key] == b[key] }
      raise Benchmark::Error, "Unexpected environment differences: #{'#{changed.join(", ")}'}" unless changed.empty?
      Benchmark.compare(baseline, candidate).merge("scope" => "read-only object assertions, not persistence-equivalent tests")
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: factory_comparison.rb BASELINE/result.json CANDIDATE/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::FactoryComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
