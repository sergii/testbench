require_relative "browser_comparison"

module Testbench
  module QueryPrefetchComparison
    module_function

    def evidence(mode, rows)
      return nil unless %w[off on].include?(mode) && rows.is_a?(Array) && rows.any?
      snapshots = rows.map do |row|
        return nil unless row["query_prefetch"] == mode && row["reuse"] == "on" &&
          row.dig("diagnostics", "query_prefetch") == (mode == "on")
        profile = row.dig("diagnostics", "profile")
        return nil unless profile.is_a?(Hash) && profile["importmap_hits"] == 0 && profile["importmap_misses"] == 0
        commands = profile["commands"]
        return nil unless commands.is_a?(Hash) && commands.any?
        return nil unless commands.values.all? { |v| v.is_a?(Hash) && v["count"].is_a?(Integer) && v["count"] >= 0 }
        values = [commands.values.sum { |v| v.fetch("count") },
          commands.dig("find_handles", "count") || 0, commands.dig("node_action.visible", "count") || 0,
          commands.dig("node_action.tag_name", "count") || 0, profile["bytes_sent"], profile["bytes_received"]]
        return nil unless values.all? { |v| v.is_a?(Integer) && v >= 0 }
        values
      end
      return nil unless snapshots.each_cons(2).all? { |a,b| a.zip(b).all? { |x,y| y >= x } }
      total, finds, visibility, tags, sent, received = snapshots.last
      return nil unless total.positive? && finds.positive?
      { "mode" => mode, "ipc_calls" => total, "find_calls" => finds,
        "visibility_calls" => visibility, "tag_name_calls" => tags, "bytes_sent" => sent, "bytes_received" => received }
    end

    def compare(baseline, candidate)
      pair = [baseline, candidate]
      raise Benchmark::Error, "Expected prefetch off versus on" unless pair.map { |r| r.dig("options", "browser_query_prefetch") } == %w[off on]
      a,b = pair.map { |r| r.fetch("environment") }
      required = %w[git_sha ruby postgres postgres_image postgres_storage schema_sha256 lock_sha256 browser_lock_sha256 specdrive_commit node_version npm_version]
      raise Benchmark::Error, "Missing environment evidence" unless required.all? { |k| a[k] && b[k] }
      changes = (a.keys | b.keys).reject { |k| k == "browser_query_prefetch" || a[k] == b[k] }
      raise Benchmark::Error, "Unexpected environment differences: #{changes.join(', ')}" unless changes.empty?
      pair.each do |r|
        mode = r.dig("options", "browser_query_prefetch")
        unless r.dig("options", "browser_driver") == "specdrive" && r.dig("options", "browser_reuse") == "on" &&
          r.dig("options", "browser_importmap_cache").nil? && r.dig("environment", "browser_reuse") == "on" &&
          r.dig("environment", "browser_query_prefetch") == mode &&
          r.fetch("samples", []).any? && r["samples"].all? { |s| s["valid"] && s["browser_evidence_valid"] && s.dig("query_prefetch_evidence", "mode") == mode }
          raise Benchmark::Error, "Missing validated prefetch and persistent PID evidence"
        end
      end
      metrics = %w[ipc_calls find_calls visibility_calls tag_name_calls bytes_sent bytes_received]
      evidence = pair.map { |r| r["samples"].select { |s| s["phase"] == "measured" }.map { |s| s.fetch("query_prefetch_evidence") } }
      medians = evidence.map { |samples| metrics.to_h { |key| [key, Benchmark.statistics(samples.map { |s| s.fetch(key) }).fetch("median")] } }
      Benchmark.compare(baseline, candidate).merge("scope" => "profiled Specdrive query prefetch off vs on; persistent worker, Importmap cache disabled",
        "measured_prefetch_evidence" => evidence, "median_ipc_metrics" => medians)
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: query_prefetch_comparison.rb OFF/result.json ON/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::QueryPrefetchComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
