require_relative "storage_comparison"

module Testbench
  module TuningComparison
    module_function

    EXPECTED = {
      "fsync" => ["on", "off"],
      "synchronous_commit" => ["on", "off"],
      "full_page_writes" => ["on", "off"],
      "shared_buffers" => ["16384", "32768"]
    }.freeze

    def compare(setting, baseline, candidate)
      expected = EXPECTED.fetch(setting) { raise Benchmark::Error, "Unsupported setting" }
      a, b = [baseline, candidate].map { |result| result.fetch("environment") }
      unless StorageComparison::REQUIRED_PRESENT.all? { |key| a[key] && b[key] }
        raise Benchmark::Error, "Missing environment evidence"
      end
      equal_keys = StorageComparison::REQUIRED_EQUAL - ["postgres"]
      equal_keys += %w[postgres_storage postgres_data_filesystem]
      changed = equal_keys.reject { |key| a[key] == b[key] }
      raise Benchmark::Error, "Unexpected environment differences: #{changed.join(', ')}" unless changed.empty?
      unless a["db_port"] == "55433" && a["postgres_storage"].to_s.include?("volume:/var/lib/postgresql") &&
          a["postgres_data_filesystem"] && a["postgres_data_filesystem"] != "tmpfs"
        raise Benchmark::Error, "Expected isolated disk storage in both arms"
      end
      pa, pb = [a, b].map { |env| env.fetch("postgres") }
      raise Benchmark::Error, "PostgreSQL version mismatch" unless pa["version"] == pb["version"]
      sa, sb = [pa, pb].map { |pg| pg.fetch("settings") }
      unless %w[fsync synchronous_commit full_page_writes].all? { |key| sa[key] == "on" }
        raise Benchmark::Error, "Baseline durability settings must be on"
      end
      differences = (sa.keys | sb.keys).reject { |key| sa[key] == sb[key] }
      # PostgreSQL automatically sizes WAL buffers to 1/32 of shared_buffers.
      # For this fixed 128/256 MiB experiment, accept only the exact derived pair.
      derived = setting == "shared_buffers" && [sa["wal_buffers"], sb["wal_buffers"]] == %w[512 1024]
      allowed = derived ? [setting, "wal_buffers"] : [setting]
      unless differences.sort == allowed.sort && [sa[setting], sb[setting]] == expected
        raise Benchmark::Error, "Expected only #{setting} to change from #{expected[0]} to #{expected[1]}; actual changes: #{differences.join(', ')}"
      end
      Benchmark.compare(baseline, candidate).merge(
        "setting" => setting, "baseline_setting" => sa[setting], "candidate_setting" => sb[setting],
        "durability_reduced" => setting != "shared_buffers",
        "derived_settings" => derived ? { "wal_buffers" => [sa["wal_buffers"], sb["wal_buffers"]] } : {}
      )
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: tuning_comparison.rb SETTING BASELINE/result.json CANDIDATE/result.json" unless ARGV.size == 3
    setting, *paths = ARGV
    puts JSON.pretty_generate(Testbench::TuningComparison.compare(setting, *paths.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
