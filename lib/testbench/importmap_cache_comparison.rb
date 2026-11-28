require_relative "browser_comparison"

module Testbench
  module ImportmapCacheComparison
    module_function

    # Profile counters are cumulative over one persistent process.
    # Do not sum per-example snapshots or require a hit if a workload misses.
    def evidence(mode, rows)
      return nil unless %w[off on].include?(mode) && rows.is_a?(Array) && rows.any?
      counters = rows.map do |row|
        return nil unless row["importmap_cache"] == mode && row["reuse"] == "on"
        profile = row.dig("diagnostics", "profile")
        return nil unless profile.is_a?(Hash)
        values = profile.values_at("importmap_hits", "importmap_misses")
        return nil unless values.all? { |v| v.is_a?(Integer) && v >= 0 }
        values
      end
      return nil unless counters.each_cons(2).all? { |a,b| b[0] >= a[0] && b[1] >= a[1] }
      hits, misses = counters.last
      return nil if mode == "off" && (hits != 0 || misses != 0)
      return nil if mode == "on" && misses.zero?
      { "mode" => mode, "hits" => hits, "misses" => misses,
        "hit_rate" => hits + misses > 0 ? hits.to_f / (hits + misses) : nil }
    end

    def compare(baseline, candidate)
      pair = [baseline, candidate]
      raise Benchmark::Error, "Expected cache off versus on" unless pair.map { |r| r.dig("options", "browser_importmap_cache") } == %w[off on]
      a,b = pair.map { |r| r.fetch("environment") }
      required = %w[git_sha ruby postgres postgres_image postgres_storage schema_sha256 lock_sha256 browser_lock_sha256 specdrive_commit node_version npm_version]
      raise Benchmark::Error, "Missing environment evidence" unless required.all? { |k| a[k] && b[k] }
      changes = (a.keys | b.keys).reject { |k| k == "browser_importmap_cache" || a[k] == b[k] }
      raise Benchmark::Error, "Unexpected environment differences: #{changes.join(', ')}" unless changes.empty?
      pair.each do |r|
        mode = r.dig("options", "browser_importmap_cache")
        unless r.dig("options", "browser_driver") == "specdrive" &&
          r.dig("options", "browser_reuse") == "on" && r.dig("environment", "browser_reuse") == "on" &&
          r.dig("environment", "browser_importmap_cache") == mode &&
          r.fetch("samples", []).any? && r["samples"].all? { |s| s["valid"] && s["browser_evidence_valid"] && s.dig("importmap_cache_evidence", "mode") == mode }
          raise Benchmark::Error, "Missing validated cache and persistent PID evidence"
        end
      end
      Benchmark.compare(baseline, candidate).merge("scope" => "profiled Specdrive Importmap cache off vs on, same persistent worker and application",
        "measured_cache_evidence" => pair.map { |r| r["samples"].select { |s| s["phase"] == "measured" }.map { |s| s.fetch("importmap_cache_evidence") } })
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: importmap_cache_comparison.rb OFF/result.json ON/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::ImportmapCacheComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
