require_relative "benchmark"

module Testbench
  module StorageComparison
    module_function

    REQUIRED_EQUAL = %w[git_sha ruby ruby_platform rubyopt ruby_yjit_enable yjit_enabled gc_flags os cpu logical_cpus host_memory docker docker_resources postgres_image postgres lock_sha256 schema_sha256 db_port].freeze
    REQUIRED_PRESENT = %w[git_sha ruby ruby_platform os docker postgres_image postgres lock_sha256 schema_sha256 db_port].freeze

    def compare(disk, tmpfs)
      a = disk.fetch("environment")
      b = tmpfs.fetch("environment")
      unless REQUIRED_PRESENT.all? { |key| a[key] && b[key] }
        raise Benchmark::Error, "Missing required environment evidence"
      end
      changed = REQUIRED_EQUAL.reject { |key| a[key] == b[key] }
      raise Benchmark::Error, "Unexpected environment changes: #{changed.join(', ')}" unless changed.empty?
      unless a["db_port"] == "55433" && b["db_port"] == "55433" &&
          a["postgres_data_filesystem"] && a["postgres_data_filesystem"] != "tmpfs" &&
          b["postgres_data_filesystem"] == "tmpfs" &&
          a["postgres_storage"].to_s.include?("volume:/var/lib/postgresql") &&
          b["postgres_storage"].to_s.include?("/var/lib/postgresql") &&
          !b["postgres_storage"].to_s.include?("volume:/var/lib/postgresql")
        raise Benchmark::Error, "Storage evidence does not match the isolated disk/tmpfs experiment"
      end
      unless a["postgres"].dig("settings", "fsync") == "on" &&
          a["postgres"].dig("settings", "full_page_writes") == "on" &&
          a["postgres"].dig("settings", "synchronous_commit") == "on"
        raise Benchmark::Error, "Expected PostgreSQL durability defaults"
      end
      Benchmark.compare(disk, tmpfs)
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort "Usage: storage_comparison.rb DISK/result.json TMPFS/result.json" unless ARGV.size == 2
    puts JSON.pretty_generate(Testbench::StorageComparison.compare(*ARGV.map { |path| JSON.parse(File.read(path)) }))
  rescue Testbench::Benchmark::Error, JSON::ParserError, SystemCallError, KeyError => error
    warn error.message
    exit 1
  end
end
