require_relative "benchmark"

module Testbench
  module RuntimeTuningComparison
    module_function

    def compare(baseline, candidate)
      a, b = [baseline, candidate].map { |result| result.fetch("environment") }
      name = baseline.dig("options", "tuning")
      unless RuntimeTuning::EXPERIMENTS.include?(name) && name == candidate.dig("options", "tuning") &&
          [baseline.dig("options", "tuning_arm"), candidate.dig("options", "tuning_arm")] == %w[control candidate] &&
          [baseline, candidate].all? { |r| r.dig("options", "yjit") == "off" }
        raise Benchmark::Error, "Expected matched control/candidate tuning experiment"
      end
      required = %w[git_sha ruby ruby_platform os lock_sha256 schema_sha256]
      required << "bootsnap_lock_sha256" if name == "bootsnap"
      required << "jemalloc_sha256" if name == "jemalloc"
      raise Benchmark::Error, "Missing environment evidence" unless required.all? { |key| a[key] && b[key] }
      changes = (a.keys | b.keys).reject { |key| key == "tuning_arm" || a[key] == b[key] }
      raise Benchmark::Error, "Unexpected environment differences: #{changes.join(', ')}" unless changes.empty?
      result = Benchmark.compare(baseline, candidate)
      metrics = %w[allocated_objects gc_count minor_gc_count major_gc_count gc_seconds peak_rss_kib rails_require_seconds spec_helper_to_suite_end_seconds]
      result["runtime_medians"] = metrics.to_h do |key|
        [key, { "baseline" => baseline.dig("runtime_statistics", key, "median"), "candidate" => candidate.dig("runtime_statistics", key, "median") }]
      end
      result
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: runtime_tuning_comparison.rb CONTROL/result.json CANDIDATE/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::RuntimeTuningComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
