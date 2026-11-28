require "json"

module Testbench
  module RuntimeProbe
    module_function

    def start!
      @started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      @initial_gc = GC.stat
      @initial_gc_ns = GC.total_time
      @gc_timing_enabled = GC.measure_total_time
      @initial_yjit = yjit_enabled?
      @initial_heap = GC.stat_heap(0) if ENV["TESTBENCH_TUNING"] == "heap_init"
      @rails_require_seconds = nil
      RSpec.configure do |config|
        config.before(:suite) do
          Testbench::RuntimeProbe.verify_mode!
        end
        config.after(:suite) do
          Testbench::RuntimeProbe.finish!
        end
      end
    end

    def yjit_enabled?
      defined?(RubyVM::YJIT) && RubyVM::YJIT.enabled? ? true : false
    end

    def verify_mode!
      expected = ENV.fetch("TESTBENCH_YJIT_MODE") == "on"
      raise "Unexpected YJIT mode inside RSpec" unless @initial_yjit == expected && yjit_enabled? == expected
      if defined?(RubyVM::ZJIT) && RubyVM::ZJIT.respond_to?(:enabled?) && RubyVM::ZJIT.enabled?
        raise "ZJIT must be disabled for a YJIT experiment"
      end
    end

    def rails_loaded!(seconds)
      @rails_require_seconds = seconds
    end

    def peak_rss_kib
      return nil unless File.readable?("/proc/self/status")
      File.read("/proc/self/status")[/^VmHWM:\s+(\d+)\s+kB$/, 1]&.to_i
    end

    def tuning_evidence
      case ENV["TESTBENCH_TUNING"]
      when "heap_init"
        { "value" => ENV["RUBY_GC_HEAP_0_INIT_SLOTS"], "initial_heap_0" => @initial_heap }
      when "heap_growth"
        { "value" => ENV["RUBY_GC_HEAP_GROWTH_FACTOR"] }
      when "bootsnap"
        { "value" => ENV["TESTBENCH_BOOTSNAP"], "loaded" => !!defined?(Bootsnap::LoadPathCache) }
      when "jemalloc"
        maps = File.read("/proc/self/maps")
        { "value" => ENV["LD_PRELOAD"], "jemalloc_mapped" => maps.include?("libjemalloc.so") }
      end
    end

    def finish!
      verify_mode!
      stats = GC.stat
      gc_ns = GC.total_time - @initial_gc_ns
      data = {
        "yjit_enabled" => yjit_enabled?,
        "tuning_evidence" => tuning_evidence,
        "allocated_objects" => stats.fetch(:total_allocated_objects) - @initial_gc.fetch(:total_allocated_objects),
        "gc_count" => stats.fetch(:count) - @initial_gc.fetch(:count),
        "minor_gc_count" => stats.fetch(:minor_gc_count) - @initial_gc.fetch(:minor_gc_count),
        "major_gc_count" => stats.fetch(:major_gc_count) - @initial_gc.fetch(:major_gc_count),
        "gc_seconds" => @gc_timing_enabled ? gc_ns / 1_000_000_000.0 : nil,
        "peak_rss_kib" => peak_rss_kib,
        "rails_require_seconds" => @rails_require_seconds,
        "spec_helper_to_suite_end_seconds" => Process.clock_gettime(Process::CLOCK_MONOTONIC) - @started_at
      }
      File.write(ENV.fetch("TESTBENCH_RUNTIME_REPORT"), JSON.pretty_generate(data) + "\n")
    end
  end
end
