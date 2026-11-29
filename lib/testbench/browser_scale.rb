require_relative "browser_comparison"

module Testbench
  module BrowserScale
    SCALES = [100, 1000, 10000].freeze
    GC_INTERVALS = [25, 50, 100, 250, 500, 1000].freeze
    module_function

    def validate_memory(count, samples, evidence, allow_hwm_decrease: false)
      ordinals = ([1] + (25..count).step(25).to_a + [count]).uniq
      raise Benchmark::Error, "Missing or reordered memory samples" unless samples.map { |s| s["ordinal"] } == ordinals
      pid = evidence.map { |s| s["worker_pid"] }.uniq
      ids = evidence.map { |s| s["id"] }
      raise Benchmark::Error, "Memory evidence belongs to another process or example" unless pid.size == 1 &&
        samples.all? { |s| s["node_pid"] == pid.first && ids.include?(s["id"]) } &&
        samples.map { |s| s["ruby_pid"] }.uniq.size == 1 &&
        samples.first["ruby_pid"].is_a?(Integer) && samples.first["ruby_pid"].positive?
      %w[node_memory_kib ruby_memory_kib].to_h do |key|
        rows = samples.map { |s| s.fetch(key) }
        raise Benchmark::Error, "Invalid memory evidence" unless rows.all? do |r|
          r["VmRSS"].is_a?(Integer) && r["VmRSS"].positive? &&
            r["VmHWM"].is_a?(Integer) && r["VmHWM"] >= r["VmRSS"]
        end
        rss = rows.map { |r| r.fetch("VmRSS") }
        hwm = rows.map { |r| r.fetch("VmHWM") }
        decreases = hwm.each_cons(2).with_index.filter_map do |(a, b), index|
          { "ordinal" => samples[index + 1].fetch("ordinal"), "previous_kib" => a, "current_kib" => b } if b < a
        end
        raise Benchmark::Error, "Peak RSS went backwards (#{key}: #{decreases.inspect})" if decreases.any? && !allow_hwm_decrease
        [key, { "first_rss_kib" => rss.first, "last_rss_kib" => rss.last,
          "max_sampled_rss_kib" => rss.max, "peak_rss_kib" => hwm.max,
          "hwm_monotonic" => decreases.empty?, "hwm_decreases" => decreases,
          "first_quarter_median_kib" => Benchmark.statistics(rss.first([rss.size / 4, 1].max)).fetch("median"),
          "last_quarter_median_kib" => Benchmark.statistics(rss.last([rss.size / 4, 1].max)).fetch("median") }]
      end
    end

    def validate_worker_memory(samples)
      keys = %w[rss heapTotal heapUsed external arrayBuffers handles pending_requests active_fetches error_listeners]
      rows = samples.map { |sample| sample.fetch("worker_memory", {}) }
      unless rows.zip(samples).all? { |row, sample|
        row["pid"] == sample["node_pid"] &&
          keys.all? { |key| row[key].is_a?(Integer) && row[key] >= 0 } &&
          row["rss"].positive? && row["heapTotal"] >= row["heapUsed"] &&
          [true, false].include?(row["has_document"]) &&
          [true, false].include?(row["confirm_armed"])
      }
        raise Benchmark::Error, "Missing or invalid worker memory evidence"
      end
      keys.to_h do |key|
        values = rows.map { |row| row.fetch(key) }
        quarter = [values.size / 4, 1].max
        [key, { "first" => values.first, "last" => values.last, "max" => values.max,
          "first_quarter_median" => Benchmark.statistics(values.first(quarter)).fetch("median"),
          "last_quarter_median" => Benchmark.statistics(values.last(quarter)).fetch("median") }]
      end
    end

    def validate_post_reset_memory(before, after)
      identity = %w[ordinal id node_pid ruby_pid]
      unless before.map { |row| row.values_at(*identity) } == after.map { |row| row.values_at(*identity) }
        raise Benchmark::Error, "Missing or mismatched post-reset samples"
      end
      summary = validate_worker_memory(after)
      unless after.all? { |row|
        state = row.fetch("worker_memory")
        state["has_document"] == false && state["confirm_armed"] == false &&
          %w[handles pending_requests active_fetches error_listeners].all? { |key| state[key] == 0 }
      }
        raise Benchmark::Error, "Worker retained tracked resources after reset"
      end
      summary
    end

    def gc_ordinals(count, interval)
      raise Benchmark::Error, "Unsupported GC interval" unless GC_INTERVALS.include?(interval)
      ([1] + (interval..count).step(interval).to_a + [count]).uniq
    end

    def validate_gc_memory(reset_samples, gc_samples, interval: 25)
      expected = gc_ordinals(reset_samples.last.fetch("ordinal"), interval)
      selected = reset_samples.select { |row| expected.include?(row.fetch("ordinal")) }
      raise Benchmark::Error, "Missing GC schedule observations" unless selected.map { |row| row.fetch("ordinal") } == expected
      summary = validate_post_reset_memory(selected, gc_samples)
      unless gc_samples.all? { |row|
        elapsed = row["gc_command_seconds"]
        row.fetch("worker_memory")["gc_completed"] == true &&
          elapsed.is_a?(Numeric) && elapsed.finite? && elapsed >= 0
      }
        raise Benchmark::Error, "Missing completed GC or timing evidence"
      end
      summary
    end

    def audit_database!
      source = 'c=ActiveRecord::Base.connection; abort "Wrong database" unless c.select_value("SELECT current_database()") == "testbench_test"; dirty=(c.tables-%w[schema_migrations ar_internal_metadata]).select { |t| c.select_value("SELECT EXISTS (SELECT 1 FROM #{c.quote_table_name(t)})") }; abort "Dirty database: #{dirty.join(", ")}" unless dirty.empty?; puts "SCALE_DATABASE_EMPTY"'
      output, status = Open3.capture2e({ "RAILS_ENV" => "test", "RACK_ENV" => "test" },
        "bundle", "exec", "rails", "runner", "-e", "test", source, chdir: Benchmark::ROOT)
      raise Benchmark::Error, "DB isolation audit failed: #{output}" unless status.success? && output.lines.any? { |l| l.strip == "SCALE_DATABASE_EMPTY" }
    end

    def run(counts, memory_state: false, post_reset: false, forced_gc: false, gc_interval: nil)
      raise Benchmark::Error, "GC interval requires forced GC mode" if gc_interval && !forced_gc
      gc_interval ||= 25 if forced_gc
      gc_ordinals(100, gc_interval) if forced_gc
      post_reset ||= forced_gc
      memory_state ||= post_reset
      raise Benchmark::Error, "Choose 100, 1000 or 10000 in ascending order" unless counts.any? && counts == counts.uniq.sort && (counts - SCALES).empty?
      directory = File.join(Benchmark::ROOT, "benchmarks/results", "browser-endurance-#{Time.now.utc.strftime('%Y%m%dT%H%M%S')}-#{SecureRandom.hex(4)}")
      FileUtils.mkdir_p(directory)
      FileUtils.cp(File.join(Benchmark::ROOT, "Gemfile.browser_scale.lock"), directory)
      result = { "status" => "running", "scales" => counts, "mode" => "persistent-worker-on; importmap cache and prefetch off",
        "worker_memory_enabled" => memory_state, "post_reset_enabled" => post_reset, "forced_gc_enabled" => forced_gc, "gc_interval" => gc_interval, "environment" => Benchmark.environment.merge("node" => Benchmark.capture("node", "--version"),
          "npm" => Benchmark.capture("npm", "--version"), "scale_lock_sha256" => Benchmark.file_digest("Gemfile.browser_scale.lock"),
          "workload_sha256" => Benchmark.workload_digest), "samples" => [] }
      save = -> { File.write(File.join(directory, "result.json"), JSON.pretty_generate(result)) }
      save.call
      begin
        counts.each do |count|
          audit_database!
          prefix = File.join(directory, count.to_s)
          command = ["bin/test", "synthetic-browser", "--require", "./benchmarks/workloads/scale_probe.rb", "--seed", "12345",
            "--format", "json", "--out", "#{prefix}.rspec.json"]
          row = Benchmark.execute(command, log_path: "#{prefix}.log", timeout: 7200,
            env: { "TESTBENCH_EXAMPLES" => count.to_s, "TESTBENCH_BROWSER_DRIVER" => "specdrive",
              "TESTBENCH_BROWSER_REUSE" => "on", "TESTBENCH_BROWSER_REPORT" => "#{prefix}.browser.jsonl",
              "TESTBENCH_SCALE_MEMORY_STATE" => memory_state ? "1" : "0",
              "TESTBENCH_SCALE_POST_RESET_REPORT" => post_reset ? "#{prefix}.post-reset.jsonl" : nil,
              "SPECDRIVE_DIAGNOSTIC_GC" => forced_gc ? "1" : nil,
              "TESTBENCH_SCALE_GC_REPORT" => forced_gc ? "#{prefix}.post-gc.jsonl" : nil,
              "TESTBENCH_SCALE_GC_INTERVAL" => gc_interval&.to_s,
              "TESTBENCH_SCALE_REPORT" => "#{prefix}.memory.jsonl" })
          row["examples"] = count
          result["samples"] << row
          save.call
          report = File.file?("#{prefix}.rspec.json") ? JSON.parse(File.read("#{prefix}.rspec.json")) : {}
          summary = report.fetch("summary", {})
          examples = report.fetch("examples", [])
          evidence = File.file?("#{prefix}.browser.jsonl") ? File.readlines("#{prefix}.browser.jsonl").map { |l| JSON.parse(l) } : []
          unless row["exit_status"] == 0 && !row["timed_out"] && summary["example_count"] == count &&
              summary["failure_count"] == 0 && summary["pending_count"] == 0 &&
              summary.fetch("errors_outside_of_examples_count", 0) == 0 && examples.size == count &&
              examples.all? { |e| e["status"] == "passed" } &&
              BrowserComparison.valid_evidence?("specdrive", examples, evidence, reuse: "on")
            warn File.readlines("#{prefix}.log").last(60).join
            raise Benchmark::Error, "Incomplete or failed #{count}-example endurance run"
          end
          samples = File.readlines("#{prefix}.memory.jsonl").map { |l| JSON.parse(l) }
          row["memory"] = validate_memory(count, samples, evidence, allow_hwm_decrease: forced_gc)
          row["worker_memory"] = validate_worker_memory(samples) if memory_state
          if post_reset
            reset_samples = File.readlines("#{prefix}.post-reset.jsonl").map { |l| JSON.parse(l) }
            row["post_reset_memory"] = validate_post_reset_memory(samples, reset_samples)
          end
          if forced_gc
            gc_samples = File.readlines("#{prefix}.post-gc.jsonl").map { |l| JSON.parse(l) }
            row["post_gc_memory"] = validate_gc_memory(reset_samples, gc_samples, interval: gc_interval)
            row["gc_command_count"] = gc_samples.size
            row["gc_command_total_seconds"] = gc_samples.sum { |sample| sample.fetch("gc_command_seconds") }
          end
          row["worker_pid"] = evidence.first.fetch("worker_pid")
          row["examples_per_second"] = count / row.fetch("wall_seconds")
          row["example_ids_sha256"] = Digest::SHA256.hexdigest(JSON.generate(examples.map { |e| e.fetch("id") }.sort))
          audit_database!
          row["database_empty_after"] = true
          row["valid"] = true
          save.call
          puts JSON.pretty_generate(row)
        end
        result["status"] = "passed"
        save.call
      rescue StandardError => error
        result["status"] = "failed"
        result["error"] = "#{error.class}: #{error.message}"
        save.call
        raise
      end
    end
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    memory_state = !!ARGV.delete("--memory-state")
    post_reset = !!ARGV.delete("--post-reset-memory")
    forced_gc = !!ARGV.delete("--forced-gc-memory")
    interval_options = ARGV.select { |arg| arg.start_with?("--gc-interval=") }
    raise ArgumentError, "Only one GC interval is allowed" if interval_options.size > 1
    gc_interval = Integer(ARGV.delete(interval_options.first).split("=", 2).last) if interval_options.any?
    Testbench::BrowserScale.run(ARGV.empty? ? [100, 1000] : ARGV.map { |v| Integer(v) }, memory_state: memory_state, post_reset: post_reset, forced_gc: forced_gc, gc_interval: gc_interval)
  rescue Testbench::Benchmark::Error, ArgumentError, SystemCallError, JSON::ParserError => error
    warn error.message
    exit 1
  end
end
