require_relative "benchmark"

module Testbench
  module RecipeComparison
    module_function

    def compare(baseline, candidate)
      a, b = [baseline, candidate].map { |result| result.fetch("environment") }
      required = %w[git_sha ruby postgres postgres_image schema_sha256 lock_sha256 recipe_lock_sha256 db_port postgres_storage postgres_data_filesystem]
      raise Benchmark::Error, "Missing environment evidence" unless required.all? { |key| a[key] && b[key] }
      unless a["db_port"] == "55433" && a["postgres_data_filesystem"] != "tmpfs" && a["postgres_storage"].include?("volume:/var/lib/postgresql")
        raise Benchmark::Error, "Expected isolated disk database"
      end
      raise Benchmark::Error, "Wrong recipe workload" unless baseline.dig("options", "workload") == "synthetic-testprof-recipes"
      changes = (a.keys | b.keys).reject { |key| key == "recipe_strategy" || a[key] == b[key] }
      raise Benchmark::Error, "Unexpected environment differences: #{changes.join(', ')}" unless changes.empty?
      Benchmark.compare(baseline, candidate)
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: recipe_comparison.rb BASELINE/result.json CANDIDATE/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::RecipeComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
