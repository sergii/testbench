require_relative "benchmark"

module Testbench
  module ParallelRunner
    WORKLOADS = { "fast" => ["fast"], "synthetic-db" => ["synthetic-db"], "synthetic-factories" => ["synthetic-factories"] }.freeze
    COUNTS = [1, 2, 4, 8, 16].freeze
    module_function

    def partition(ids, workers)
      raise Benchmark::Error, "Invalid worker count" unless COUNTS.include?(workers) && workers <= ids.size
      raise Benchmark::Error, "Duplicate example IDs" unless ids.uniq.size == ids.size
      shards = Array.new(workers) { [] }
      ids.sort.each_with_index { |id, i| shards[i % workers] << id }
      shards
    end

    def selectors(ids)
      grouped = ids.group_by { |id| id.split("[", 2).first }
      grouped.map do |path, members|
        unless members.all? { |id| id.match?(/\A(?:\.\/)?(?:spec|benchmarks\/workloads)\/[a-zA-Z0-9_\/.-]+\[\d+(?::\d+)*\]\z/) }
          raise Benchmark::Error, "Invalid example ID"
        end
        "#{path}[#{members.map { |id| id.split("[", 2).last.delete_suffix("]") }.join(",")}]"
      end
    end

    def report_ids(report)
      report.fetch("examples").map { |example| example.fetch("id") }
    end

    def verify_reports(expected, reports)
      actual = reports.flat_map { |report| report_ids(report) }
      raise Benchmark::Error, "Missing, duplicate or unexpected example IDs" unless actual.sort == expected.sort && actual.uniq.size == actual.size
      reports.each do |report|
        summary = report.fetch("summary")
        unless summary["example_count"] == report_ids(report).size &&
            summary["failure_count"] == 0 && summary["pending_count"] == 0 &&
            summary.fetch("errors_outside_of_examples_count", 0) == 0 &&
            report.fetch("examples").all? { |example| example["status"] == "passed" }
          raise Benchmark::Error, "Invalid worker result"
        end
      end
      true
    end

    def env_for(worker, examples)
      { "TESTBENCH_PARALLEL_DB" => "testbench_parallel_#{worker}", "TESTBENCH_EXAMPLES" => examples.to_s,
        "RUBYOPT" => "--yjit-disable", "RUBY_YJIT_ENABLE" => nil, "TESTBENCH_YJIT_MODE" => "off",
        "TESTBENCH_RUNTIME_REPORT" => nil, "TESTBENCH_TUNING" => nil, "TESTBENCH_PROFILE" => nil,
        "TESTBENCH_BOOTSNAP" => nil, "TESTBENCH_BOOTSNAP_CACHE" => nil, "BUNDLE_GEMFILE" => File.join(Benchmark::ROOT, "Gemfile") }
    end

    def read_json(path)
      JSON.parse(File.read(path))
    end

    def rss_kib(pid)
      return nil unless File.readable?("/proc/#{pid}/status")
      File.read("/proc/#{pid}/status")[/^VmRSS:\s+(\d+)\s+kB$/, 1]&.to_i
    rescue Errno::ENOENT, Errno::ESRCH
      nil
    end

    def run_workers(shards, directory, examples:, seed:, timeout:)
      FileUtils.mkdir_p(directory)
      start = Benchmark.monotonic
      before = Process.times
      children = {}
      results = []
      peak_rss = nil
      shards.each_with_index do |ids, i|
        worker = i + 1
        report_path = File.join(directory, "worker-#{worker}.json")
        log_path = File.join(directory, "worker-#{worker}.log")
        command = ["bin/test", *selectors(ids), "--seed", seed.to_s, "--format", "json", "--out", report_path]
        env = env_for(worker, examples)
        env["TESTBENCH_RUNTIME_REPORT"] = File.join(directory, "worker-#{worker}.runtime.json")
        pid = File.open(log_path, "w") do |log|
          Process.spawn(env, *command, chdir: Benchmark::ROOT, out: log, err: [:child, :out], pgroup: true)
        end
        children[pid] = { "worker" => worker, "example_count" => ids.size, "report" => report_path,
          "runtime_report" => env["TESTBENCH_RUNTIME_REPORT"], "log" => log_path, "started_at" => Benchmark.monotonic, "expected_ids" => ids }
      end
      until children.empty?
        current = children.keys.map { |pid| rss_kib(pid) }.compact
        peak_rss = [peak_rss || 0, current.sum].max unless current.empty?
        children.keys.each do |pid|
          reaped = Process.waitpid2(pid, Process::WNOHANG)
          next unless reaped
          item = children.delete(pid)
          status = reaped.last
          item["wall_seconds"] = Benchmark.monotonic - item.delete("started_at")
          item["exit_status"] = status.exitstatus
          results << item
          raise Benchmark::Error, "Worker #{item['worker']} failed; see #{item['log']}" unless status.success?
        end
        raise Benchmark::Error, "Parallel workload timed out" if Benchmark.monotonic - start >= timeout && !children.empty?
        sleep 0.02 unless children.empty?
      end
      wall = Benchmark.monotonic - start
      after = Process.times
      reports = results.map do |item|
        report = read_json(item["report"])
        verify_reports(item.delete("expected_ids"), [report])
        runtime = read_json(item["runtime_report"])
        raise Benchmark::Error, "Worker YJIT mode mismatch" unless runtime["yjit_enabled"] == false
        item["runtime"] = runtime
        report
      end
      verify_reports(shards.flatten, reports)
      { "wall_seconds" => wall, "child_cpu_seconds" => (after.cutime + after.cstime) - (before.cutime + before.cstime),
        "peak_sampled_worker_rss_kib" => peak_rss, "examples_per_second" => shards.flatten.size / wall,
        "workers" => results.sort_by { |r| r["worker"] } }
    ensure
      if children && !children.empty?
        children.each_key { |pid| Benchmark.stop_group(pid) }
        sleep 0.2
        children.each_key { |pid| Benchmark.kill_group(pid); Process.waitpid(pid) rescue nil }
      end
    end

    def discover(workload, directory, examples, seed)
      report = File.join(directory, "discovery.json")
      result = Benchmark.execute(["bin/test", *WORKLOADS.fetch(workload), "--seed", seed.to_s, "--dry-run", "--format", "json", "--out", report],
        log_path: File.join(directory, "discovery.log"), timeout: 180, env: env_for(1, examples))
      raise Benchmark::Error, "Discovery failed" unless result["exit_status"] == 0 && !result["timed_out"]
      data = read_json(report)
      ids = report_ids(data)
      unless ids.size.positive? && ids.uniq.size == ids.size && data.dig("summary", "example_count") == ids.size &&
          data.dig("summary", "failure_count") == 0 && data.dig("summary", "errors_outside_of_examples_count").to_i == 0
        raise Benchmark::Error, "Invalid discovery report"
      end
      raise Benchmark::Error, "Synthetic count mismatch" if workload != "fast" && ids.size != examples
      ids
    end

    def verify_empty_databases!
      sql = <<~SQL
        DO $testbench$
        DECLARE
          entry record;
          occupied boolean;
        BEGIN
          FOR entry IN SELECT tablename FROM pg_tables WHERE schemaname = 'public'
            AND tablename NOT IN ('schema_migrations', 'ar_internal_metadata')
          LOOP
            EXECUTE format('SELECT EXISTS (SELECT 1 FROM public.%I)', entry.tablename) INTO occupied;
            IF occupied THEN
              RAISE EXCEPTION 'Persistent records in %', entry.tablename;
            END IF;
          END LOOP;
        END $testbench$;
      SQL
      (1..16).each do |worker|
        output, status = Open3.capture2e("docker", "compose", "exec", "-T", "postgres", "psql",
          "-v", "ON_ERROR_STOP=1", "-U", "testbench", "-d", "testbench_parallel_#{worker}", "-c", sql, chdir: Benchmark::ROOT)
        raise Benchmark::Error, "Worker database #{worker} final check failed: #{output}" unless status.success?
      end
    end

    def main(argv)
      require "optparse"
      options = { workload: "synthetic-db", examples: 1000, runs: 3, seed: 12345, timeout: 600, workers: COUNTS }
      OptionParser.new do |o|
        o.on("--workload NAME", WORKLOADS.keys) { |v| options[:workload] = v }
        o.on("--examples N", Integer) { |v| options[:examples] = v }
        o.on("--runs N", Integer) { |v| options[:runs] = v }
        o.on("--workers LIST") { |v| options[:workers] = v.split(",").map { |x| Integer(x, 10) } }
        o.on("--seed N", Integer) { |v| options[:seed] = v }
        o.on("--timeout N", Integer) { |v| options[:timeout] = v }
      end.parse!(argv)
      raise Benchmark::Error, "Invalid arguments" unless argv.empty? && options[:examples].between?(16, 10_000) &&
        options[:runs].between?(1, 10) && options[:timeout].positive? && options[:workers].first == 1 &&
        options[:workers].uniq == options[:workers] && (options[:workers] - COUNTS).empty?
      unless ENV["TESTBENCH_EXPERIMENT_DB"] == "1" && ENV["TESTBENCH_DB_PORT"] == "55433" &&
          ENV.fetch("COMPOSE_PROJECT_NAME", "").start_with?("testbench-storage-parallel-")
        raise Benchmark::Error, "Use bin/benchmark-parallel for isolated databases"
      end
      directory = File.join(Benchmark::ROOT, "benchmarks/results", "parallel-#{Time.now.utc.strftime('%Y%m%dT%H%M%S')}-#{SecureRandom.hex(4)}")
      FileUtils.mkdir_p(directory)
      metadata = Benchmark.environment
      raise Benchmark::Error, "Missing PostgreSQL evidence" unless metadata["postgres"]
      ids = discover(options[:workload], directory, options[:examples], options[:seed])
      result = { "format_version" => 1, "status" => "running", "options" => options,
        "environment" => metadata, "workload_sha256" => Benchmark.workload_digest, "example_count" => ids.size,
        "example_ids_sha256" => Digest::SHA256.hexdigest(JSON.generate(ids.sort)), "blocks" => [] }
      output = File.join(directory, "parallel.json")
      save = -> { File.write(output, JSON.pretty_generate(result) + "\n") }
      save.call
      # Sweep forward then reverse to reduce order bias; each block has a warmup.
      (options[:workers] + options[:workers].reverse).each_with_index do |count, block_index|
        shards = partition(ids, count)
        block = { "worker_count" => count, "samples" => [] }
        result["blocks"] << block
        save.call
        (options[:runs] + 1).times do |i|
          sample = run_workers(shards, File.join(directory, "block-#{block_index+1}", "sample-#{i}"), examples: options[:examples], seed: options[:seed], timeout: options[:timeout])
          sample["phase"] = i.zero? ? "warmup" : "measured"
          block["samples"] << sample
          save.call
          puts "#{count} workers / block #{block_index+1} / #{sample['phase']}: #{sample['wall_seconds'].round(3)} s"
        end
      end
      metrics = %w[wall_seconds child_cpu_seconds peak_sampled_worker_rss_kib examples_per_second]
      result["summary"] = options[:workers].map do |count|
        samples = result["blocks"].select { |b| b["worker_count"] == count }.flat_map { |b| b["samples"].drop(1) }
        { "worker_count" => count, "metrics" => metrics.to_h { |k| [k, Benchmark.statistics(samples.filter_map { |s| s[k] })] } }
      end
      baseline = result["summary"].first.dig("metrics", "wall_seconds", "median")
      result["summary"].each do |row|
        row["speedup"] = baseline / row.dig("metrics", "wall_seconds", "median")
        row["efficiency"] = row["speedup"] / row["worker_count"]
      end
      verify_empty_databases!
      result["empty_worker_databases_verified"] = true
      result["status"] = "passed"
      save.call
      puts JSON.pretty_generate(result["summary"])
      puts "Results: #{output}"
      0
    rescue Benchmark::Error, OptionParser::ParseError, ArgumentError, SystemCallError, JSON::ParserError, KeyError => error
      if result && save
        result["status"] = "failed"
        result["error"] = error.message
        save.call
      end
      warn error.message
      1
    end
  end
end

exit Testbench::ParallelRunner.main(ARGV) if $PROGRAM_NAME == __FILE__
