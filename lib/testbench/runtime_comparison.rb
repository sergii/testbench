require_relative "benchmark"

module Testbench
  module RuntimeComparison
    module_function

    def compare(baseline, candidate)
      a, b = [baseline, candidate].map { |r| r.fetch("environment") }
      unless [baseline.dig("options", "yjit"), candidate.dig("options", "yjit")] == %w[off on]
        raise Benchmark::Error, "Expected YJIT off versus on"
      end
      required = %w[git_sha ruby ruby_platform os lock_sha256 schema_sha256]
      raise Benchmark::Error, "Missing environment evidence" unless required.all? { |key| a[key] && b[key] }
      changes = (a.keys | b.keys).reject { |key| key == "requested_yjit" || a[key] == b[key] }
      raise Benchmark::Error, "Unexpected environment differences: #{changes.join(', ')}" unless changes.empty?
      result = Benchmark.compare(baseline, candidate)
      metrics = %w[allocated_objects gc_count minor_gc_count major_gc_count gc_seconds peak_rss_kib rails_require_seconds spec_helper_to_suite_end_seconds]
      result["runtime_medians"] = metrics.to_h do |key|
        [key, { "baseline" => baseline.dig("runtime_statistics", key, "median"),
                "candidate" => candidate.dig("runtime_statistics", key, "median") }]
      end
      result
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: runtime_comparison.rb OFF/result.json ON/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::RuntimeComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
