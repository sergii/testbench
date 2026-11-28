require "json"
require "digest"
require "fileutils"
require "open3"
require "rbconfig"
require "time"
require "securerandom"
require_relative "runtime_tuning"

module Testbench
  module Benchmark
    ROOT = File.expand_path("../..", __dir__)
    SYNTHETIC_WORKLOADS = %w[synthetic-unit synthetic-db synthetic-factories synthetic-requests synthetic-factory-strategies synthetic-persisted-setup synthetic-testprof-recipes synthetic-browser].freeze
    WORKLOADS = (%w[all fast unit models requests queries services jobs rack selenium gherkin] + SYNTHETIC_WORKLOADS).freeze
    class Error < StandardError; end

    module_function

    def percentile(values, fraction)
      sorted = values.sort
      return nil if sorted.empty?
      position = (sorted.size - 1) * fraction
      lower = position.floor
      upper = position.ceil
      sorted[lower] + (sorted[upper] - sorted[lower]) * (position - lower)
    end

    def statistics(values)
      return {} if values.empty?
      mean = values.sum.to_f / values.size
      {
        "samples" => values.size, "min" => values.min, "max" => values.max,
        "mean" => mean, "median" => percentile(values, 0.5),
        "p95" => percentile(values, 0.95),
        "stddev" => Math.sqrt(values.sum { |v| (v - mean)**2 } / values.size)
      }
    end

    def capture(*command)
      output, status = Open3.capture2e(*command, chdir: ROOT)
      status.success? ? output.strip : nil
    rescue Errno::ENOENT
      nil
    end

    def file_digest(path)
      Digest::SHA256.file(File.join(ROOT, path)).hexdigest
    end

    def workload_digest
      files = Dir.glob("spec/**/*", base: ROOT).select { |path| File.file?(File.join(ROOT, path)) }
      files.concat(Dir.glob("benchmarks/workloads/**/*", base: ROOT).select { |path| File.file?(File.join(ROOT, path)) })
      files.concat(Dir.glob("benchmarks/fixtures/**/*", base: ROOT).select { |path| File.file?(File.join(ROOT, path)) })
      files.concat(%w[.rspec bin/test])
      digest = Digest::SHA256.new
      files.sort.each { |path| digest.update(path + "\0" + file_digest(path) + "\0") }
      digest.hexdigest
    end

    def environment
      pg = capture("docker", "compose", "exec", "-T", "postgres", "psql", "-U", "testbench", "-d", "testbench_test",
        "-At", "-c", "SELECT json_build_object('version', version(), 'settings', (SELECT json_object_agg(name, setting) FROM pg_settings WHERE name IN ('shared_buffers','fsync','synchronous_commit','full_page_writes','work_mem','maintenance_work_mem','effective_cache_size','max_connections','wal_level','jit','autovacuum','max_wal_size','checkpoint_timeout','max_parallel_workers_per_gather','random_page_cost','effective_io_concurrency','wal_compression','commit_delay','wal_buffers','max_worker_processes','max_parallel_workers')))")
      docker_id = capture("docker", "compose", "ps", "-q", "postgres")
      browser = [
        ["google-chrome", "--version"], ["chromium", "--version"],
        ["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "--version"],
        ["chromedriver", "--version"]
      ].filter_map { |command| capture(*command) }.first
      {
        "git_sha" => capture("git", "rev-parse", "HEAD"),
        "git_dirty" => capture("git", "status", "--porcelain") != "",
        "ruby" => RUBY_DESCRIPTION, "ruby_platform" => RUBY_PLATFORM,
        "rubyopt" => ENV["RUBYOPT"], "ruby_yjit_enable" => ENV["RUBY_YJIT_ENABLE"],
        "yjit_enabled" => defined?(RubyVM::YJIT) ? RubyVM::YJIT.enabled? : nil,
        "gc_flags" => ENV.select { |key, _| key.start_with?("RUBY_GC_") },
        "os" => capture("uname", "-srm"),
        "cpu" => capture("sysctl", "-n", "machdep.cpu.brand_string") || capture("grep", "-m1", "model name", "/proc/cpuinfo") || capture("uname", "-m"),
        "logical_cpus" => capture("getconf", "_NPROCESSORS_ONLN"),
        "host_memory" => capture("sysctl", "-n", "hw.memsize") || capture("grep", "MemTotal", "/proc/meminfo"),
        "docker" => capture("docker", "version", "--format", "{{.Server.Version}}"),
        "docker_resources" => capture("docker", "info", "--format", "{{.NCPU}} CPUs, {{.MemTotal}} bytes"),
        "postgres_image" => docker_id && !docker_id.empty? ? capture("docker", "inspect", "--format", "{{.Image}}", docker_id) : nil,
        "postgres_storage" => docker_id && !docker_id.empty? ? capture("docker", "inspect", "--format", "{{range .Mounts}}{{.Type}}:{{.Destination}};{{end}} tmpfs={{json .HostConfig.Tmpfs}}", docker_id) : nil,
        "postgres_data_filesystem" => capture("docker", "compose", "exec", "-T", "postgres", "sh", "-c", 'stat -f -c %T "$PGDATA"'),
        "postgres" => pg ? JSON.parse(pg) : nil,
        "db_port" => ENV.fetch("TESTBENCH_DB_PORT", "55432"),
        "experiment_compose_sha256" => ENV["COMPOSE_FILE"] && File.file?(ENV["COMPOSE_FILE"]) ? Digest::SHA256.file(ENV["COMPOSE_FILE"]).hexdigest : nil,
        "browser" => browser,
        "lock_sha256" => file_digest("Gemfile.lock"),
        "schema_sha256" => file_digest("db/schema.rb"),
        "compose_sha256" => file_digest("compose.yml")
      }
    rescue JSON::ParserError => error
      raise Error, "Cannot parse PostgreSQL metadata: #{error.message}"
    end

    def monotonic
      Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end

    def stop_group(pid)
      Process.kill("TERM", -pid)
    rescue Errno::ESRCH
      nil
    end

    def kill_group(pid)
      Process.kill("KILL", -pid)
    rescue Errno::ESRCH
      nil
    end

    def execute(command, log_path:, timeout:, env: {})
      start = monotonic
      before = Process.times
      pid = nil
      status = nil
      timed_out = false
      File.open(log_path, "w") do |log|
        pid = Process.spawn(env, *command, chdir: ROOT, out: log, err: [:child, :out], pgroup: true)
        loop do
          result = Process.waitpid2(pid, Process::WNOHANG)
          if result
            status = result.last
            break
          end
          if monotonic - start >= timeout
            timed_out = true
            stop_group(pid)
            sleep 0.5
            kill_group(pid)
            _, status = Process.waitpid2(pid)
            break
          end
          sleep 0.02
        end
      end
      after = Process.times
      { "wall_seconds" => monotonic - start,
        "child_user_cpu_seconds" => after.cutime - before.cutime,
        "child_system_cpu_seconds" => after.cstime - before.cstime,
        "exit_status" => status.exitstatus, "signal" => status.termsig, "timed_out" => timed_out }
    ensure
      if pid && !status
        stop_group(pid)
        kill_group(pid)
        Process.waitpid(pid) rescue nil
      end
    end

    def run_sample(directory, label, options)
      report_path = File.join(directory, "#{label}.rspec.json")
      log_path = File.join(directory, "#{label}.log")
      command = ["bin/test", options[:workload], "--seed", options[:seed].to_s, "--format", "json", "--out", report_path]
      env = { "TESTBENCH_EXAMPLES" => options[:examples]&.to_s, "TESTBENCH_FACTORY_STRATEGY" => options[:factory_strategy], "TESTBENCH_SETUP_STRATEGY" => options[:setup_strategy], "TESTBENCH_RECIPE_STRATEGY" => options[:recipe_strategy] }
      runtime_path = File.join(directory, "#{label}.runtime.json")
      env.merge!(RuntimeTuning.child_env(options[:tuning], options[:tuning_arm], directory, jemalloc_path: options[:jemalloc_path])) if options[:tuning]
      if options[:yjit]
        env["TESTBENCH_RUNTIME_REPORT"] = runtime_path
        env["TESTBENCH_YJIT_MODE"] = options[:yjit]
        env["RUBYOPT"] = options[:yjit] == "on" ? "--yjit" : "--yjit-disable"
        env["RUBY_YJIT_ENABLE"] = nil
      else
        env["TESTBENCH_RUNTIME_REPORT"] = nil
        env["TESTBENCH_YJIT_MODE"] = nil
      end
      if !options[:tuning]
        env["TESTBENCH_TUNING"] = nil
        env["TESTBENCH_BOOTSNAP"] = nil
        env["TESTBENCH_BOOTSNAP_CACHE"] = nil
      end
      browser_report = File.join(directory, "#{label}.browser.jsonl")
      env["TESTBENCH_BROWSER_DRIVER"] = options[:browser_driver]
      env["TESTBENCH_BROWSER_REUSE"] = options[:browser_reuse]
      env["TESTBENCH_BROWSER_IMPORTMAP_CACHE"] = options[:browser_importmap_cache]
      env["TESTBENCH_BROWSER_QUERY_PREFETCH"] = options[:browser_query_prefetch]
      env["TESTBENCH_BROWSER_REPORT"] = options[:browser_driver] ? browser_report : nil
      result = execute(command, log_path: log_path, timeout: options[:timeout], env: env)
      report = File.file?(report_path) ? JSON.parse(File.read(report_path)) : {}
      summary = report.fetch("summary", {})
      result.merge!("label" => label, "command" => command, "rspec_summary" => summary,
        "rspec_report" => File.basename(report_path), "log" => File.basename(log_path))
      result["valid"] = result["exit_status"] == 0 && !result["timed_out"] &&
        summary.fetch("example_count", 0).positive? && summary["failure_count"] == 0 && summary["pending_count"] == 0 &&
        summary.fetch("errors_outside_of_examples_count", 0) == 0
      unless result["valid"]
        warn "Invalid sample #{label}: #{summary.inspect}; exit=#{result['exit_status']}"
        report.fetch("examples", []).reject { |example| example["status"] == "passed" }.each do |example|
          exception = example.fetch("exception", {})
          warn "#{example['id']} #{example['status']}: #{exception['class']}: #{exception['message'].to_s[0, 4000]}"
          warn Array(exception["backtrace"]).first(8).join("\n")
        end
        warn File.readlines(log_path).last(40).join
      end
      if options[:examples] && summary["example_count"] != options[:examples]
        result["valid"] = false
        warn "Expected #{options[:examples]} examples, got #{summary['example_count']}"
      end
      if options[:yjit]
        runtime = File.file?(runtime_path) ? JSON.parse(File.read(runtime_path)) : {}
        result["runtime"] = runtime
        result["runtime_report"] = File.basename(runtime_path)
        unless runtime["yjit_enabled"] == (options[:yjit] == "on") &&
            %w[allocated_objects gc_count minor_gc_count major_gc_count spec_helper_to_suite_end_seconds].all? { |key| runtime[key].is_a?(Numeric) && runtime[key] >= 0 } &&
            (options[:workload] == "synthetic-unit" || runtime["rails_require_seconds"].is_a?(Numeric))
          result["valid"] = false
          warn "Missing or inconsistent RSpec runtime evidence in #{label}"
        end
      end
      if options[:tuning] && !RuntimeTuning.evidence_valid?(options[:tuning], options[:tuning_arm], result.dig("runtime", "tuning_evidence"), jemalloc_path: options[:jemalloc_path])
        result["valid"] = false
        warn "Missing or inconsistent tuning evidence in #{label}"
      end
      if options[:browser_driver]
        require_relative "browser_comparison"
        evidence = File.file?(browser_report) ? File.readlines(browser_report).map { |line| JSON.parse(line) } : []
        result["browser_evidence_valid"] = BrowserComparison.valid_evidence?(options[:browser_driver], report.fetch("examples", []), evidence, reuse: options[:browser_reuse]) &&
          summary["example_count"] == BrowserComparison.expected_count(options[:workload], options[:examples])
        if options[:browser_importmap_cache]
          require_relative "importmap_cache_comparison"
          result["importmap_cache_evidence"] = ImportmapCacheComparison.evidence(options[:browser_importmap_cache], evidence)
          result["browser_evidence_valid"] &&= !result["importmap_cache_evidence"].nil?
        end
        if options[:browser_query_prefetch]
          require_relative "query_prefetch_comparison"
          result["query_prefetch_evidence"] = QueryPrefetchComparison.evidence(options[:browser_query_prefetch], evidence)
          result["browser_evidence_valid"] &&= !result["query_prefetch_evidence"].nil?
        end
        result["browser_report"] = File.basename(browser_report)
        result["valid"] &&= result["browser_evidence_valid"]
        warn "Browser evidence or full suite count mismatch in #{label}" unless result["browser_evidence_valid"]
      end
      result["example_ids_sha256"] = Digest::SHA256.hexdigest(JSON.generate(report.fetch("examples", []).map { |example| example.fetch("id") }.sort)) if result["valid"]
      result["examples_per_second"] = summary["example_count"] / result["wall_seconds"] if result["valid"]
      result
    rescue JSON::ParserError => error
      result.merge("label" => label, "valid" => false, "error" => error.message, "log" => File.basename(log_path))
    end

    def write_results(directory, manifest)
      require "csv"
      File.write(File.join(directory, "result.json"), JSON.pretty_generate(manifest) + "\n")
      CSV.open(File.join(directory, "samples.csv"), "w") do |csv|
        csv << %w[label phase valid wall_seconds child_user_cpu_seconds child_system_cpu_seconds examples failures pending rspec_duration examples_per_second exit_status]
        manifest["samples"].each do |sample|
          summary = sample.fetch("rspec_summary", {})
          csv << [sample["label"], sample["phase"], sample["valid"], sample["wall_seconds"],
            sample["child_user_cpu_seconds"], sample["child_system_cpu_seconds"], summary["example_count"],
            summary["failure_count"], summary["pending_count"], summary["duration"], sample["examples_per_second"], sample["exit_status"]]
        end
      end
    end

    def run(argv)
      options = { profile: "baseline", workload: "all", runs: 5, warmup: 1, seed: 12345, timeout: 600 }
      parser = OptionParser.new do |o|
        o.banner = "Usage: bin/benchmark run [options]"
        o.on("--profile NAME") { |v| options[:profile] = v }
        o.on("--run-id NAME") { |v| options[:run_id] = v }
        o.on("--workload NAME", WORKLOADS) { |v| options[:workload] = v }
        o.on("--factory-strategy NAME", %w[create build build_stubbed]) { |v| options[:factory_strategy] = v }
        o.on("--setup-strategy NAME", %w[per_example shared_graph yaml_fixtures]) { |v| options[:setup_strategy] = v }
        o.on("--recipe-strategy NAME", %w[let_per_example let_it_be explicit_associations factory_default]) { |v| options[:recipe_strategy] = v }
        o.on("--tuning NAME", RuntimeTuning::EXPERIMENTS) { |v| options[:tuning] = v }
        o.on("--tuning-arm NAME", RuntimeTuning::ARMS) { |v| options[:tuning_arm] = v }
        o.on("--jemalloc-path PATH") { |v| options[:jemalloc_path] = v }
        o.on("--yjit MODE", %w[on off]) { |v| options[:yjit] = v }
        o.on("--browser-query-prefetch MODE", %w[on off]) { |v| options[:browser_query_prefetch] = v }
        o.on("--browser-importmap-cache MODE", %w[on off]) { |v| options[:browser_importmap_cache] = v }
        o.on("--browser-reuse MODE", %w[on off]) { |v| options[:browser_reuse] = v }
        o.on("--browser-driver NAME", %w[selenium specdrive]) { |v| options[:browser_driver] = v }
        o.on("--examples N", Integer) { |v| options[:examples] = v }
        o.on("--runs N", Integer) { |v| options[:runs] = v }
        o.on("--warmup N", Integer) { |v| options[:warmup] = v }
        o.on("--seed N", Integer) { |v| options[:seed] = v }
        o.on("--timeout SECONDS", Integer) { |v| options[:timeout] = v }
        o.on("-h", "--help") { puts o; return 0 }
      end
      parser.parse!(argv)
      raise Error, "Unexpected arguments: #{argv.join(' ')}" unless argv.empty?
      raise Error, "Invalid profile" unless options[:profile].match?(/\A[a-zA-Z0-9][a-zA-Z0-9_-]{0,63}\z/)
      raise Error, "Runs must be 1..100; warmup 0..20; timeout positive" unless options[:runs].between?(1, 100) && options[:warmup].between?(0, 20) && options[:timeout].positive?
      if SYNTHETIC_WORKLOADS.include?(options[:workload])
        options[:examples] ||= 100
        raise Error, "Examples must be 1..10000" unless options[:examples].between?(1, 10_000)
      elsif options[:examples]
        raise Error, "--examples is only valid for synthetic workloads"
      end
      recipe = options[:workload] == "synthetic-testprof-recipes"
      profile_bundle = File.basename(ENV.fetch("BUNDLE_GEMFILE", "Gemfile")) == "Gemfile.profile"
      raise Error, "Profiling is not permitted in timed benchmarks" if ENV["TESTBENCH_PROFILE"] == "1" || (profile_bundle && !recipe)
      if recipe
        raise Error, "Recipe benchmark requires the matched profiling bundle" unless profile_bundle
        raise Error, "Specify --recipe-strategy" unless options[:recipe_strategy]
        profiling_flags = %w[FPROF FDOC EVENT_PROF RD_PROF TAG_PROF TPS_PROF TEST_STACK_PROF TEST_RUBY_PROF TEST_MEM_PROF TEST_VERNIER FACTORY_DEFAULT_PROF FACTORY_DEFAULT_STATS FACTORY_DEFAULT_SUMMARY FACTORY_DEFAULT_DISABLED]
        raise Error, "Unset profiler or recipe override flags" if profiling_flags.any? { |flag| ENV.key?(flag) }
      elsif options[:recipe_strategy]
        raise Error, "--recipe-strategy is only valid for synthetic-testprof-recipes"
      end
      if options[:workload] == "synthetic-factory-strategies"
        options[:factory_strategy] ||= "create"
      elsif options[:factory_strategy]
        raise Error, "--factory-strategy is only valid for synthetic-factory-strategies"
      end
      if options[:workload] == "synthetic-persisted-setup"
        options[:setup_strategy] ||= "per_example"
      elsif options[:setup_strategy]
        raise Error, "--setup-strategy is only valid for synthetic-persisted-setup"
      end
      if options[:yjit]
        raise Error, "YJIT mode is supported only for fast, synthetic-unit, synthetic-db and synthetic-factories" unless %w[fast synthetic-unit synthetic-db synthetic-factories].include?(options[:workload])
        raise Error, "Unset RUBYOPT and RUBY_YJIT_ENABLE for explicit runtime experiments" if ENV.key?("RUBYOPT") || ENV.key?("RUBY_YJIT_ENABLE")
      end
      bootsnap_bundle = File.basename(ENV.fetch("BUNDLE_GEMFILE", "Gemfile")) == "Gemfile.bootsnap"
      if options[:tuning]
        raise Error, "Tuning requires explicit YJIT off and a control/candidate arm" unless options[:yjit] == "off" && RuntimeTuning::ARMS.include?(options[:tuning_arm])
        raise Error, "Unset external GC and allocator overrides" if ENV.keys.any? { |key| key.start_with?("RUBY_GC_") || %w[LD_PRELOAD MALLOC_CONF TESTBENCH_BOOTSNAP TESTBENCH_BOOTSNAP_CACHE].include?(key) }
        raise Error, "Bootsnap requires its matched bundle and Rails workload" unless bootsnap_bundle == (options[:tuning] == "bootsnap") && (options[:tuning] != "bootsnap" || options[:workload] != "synthetic-unit")
        raise Error, "jemalloc requires Linux and a valid library path" if options[:tuning] == "jemalloc" && (!RUBY_PLATFORM.include?("linux") || !options[:jemalloc_path] || !File.file?(options[:jemalloc_path]))
        raise Error, "Unexpected jemalloc path" if options[:tuning] != "jemalloc" && options[:jemalloc_path]
      elsif options[:tuning_arm] || options[:jemalloc_path] || bootsnap_bundle
        raise Error, "Tuning options and Bootsnap bundle require --tuning"
      end
      browser_bundle = File.basename(ENV.fetch("BUNDLE_GEMFILE", "Gemfile")) == "Gemfile.browser"
      if options[:browser_driver]
        raise Error, "Browser comparison requires matched bundle and full browser workload" unless browser_bundle && %w[selenium gherkin synthetic-browser].include?(options[:workload])
        raise Error, "Browser comparison does not mix other tuning modes" if options[:yjit] || options[:tuning]
        raise Error, "Unset Specdrive overrides" if ENV.keys.any? { |key| key.start_with?("DOMSTRIDE_", "SPECDRIVE_") }
        raise Error, "Worker reuse requires Specdrive" if options[:browser_reuse] && options[:browser_driver] != "specdrive"
        if options[:browser_importmap_cache] && (options[:browser_driver] != "specdrive" || options[:browser_reuse] != "on")
          raise Error, "Importmap cache requires persistent Specdrive"
        end
        if options[:browser_query_prefetch] && (options[:browser_driver] != "specdrive" || options[:browser_reuse] != "on" || options[:browser_importmap_cache])
          raise Error, "Query prefetch requires persistent Specdrive and no Importmap cache experiment"
        end
      elsif browser_bundle || options[:browser_reuse] || options[:browser_importmap_cache] || options[:browser_query_prefetch] || options[:workload] == "synthetic-browser"
        raise Error, "Browser bundle requires --browser-driver"
      end
      metadata = environment
      if options[:browser_driver]
        metadata["browser_driver"] = options[:browser_driver]
        metadata["browser_reuse"] = options[:browser_reuse] if options[:browser_reuse]
        metadata["browser_importmap_cache"] = options[:browser_importmap_cache] if options[:browser_importmap_cache]
        metadata["browser_query_prefetch"] = options[:browser_query_prefetch] if options[:browser_query_prefetch]
        metadata["browser_lock_sha256"] = file_digest("Gemfile.browser.lock")
        metadata["specdrive_commit"] = File.read(File.join(ROOT, "Gemfile.browser.lock"))[/^  revision: ([a-f0-9]{40})$/, 1]
        metadata["node_version"] = capture("node", "--version")
        metadata["npm_version"] = capture("npm", "--version")
      end
      if options[:tuning]
        metadata["tuning"] = options[:tuning]
        metadata["tuning_arm"] = options[:tuning_arm]
        metadata["bootsnap_lock_sha256"] = file_digest("Gemfile.bootsnap.lock") if bootsnap_bundle
        metadata["jemalloc_sha256"] = Digest::SHA256.file(options[:jemalloc_path]).hexdigest if options[:jemalloc_path]
      end
      metadata["requested_yjit"] = options[:yjit] if options[:yjit]
      if recipe
        metadata["recipe_strategy"] = options[:recipe_strategy]
        metadata["recipe_lock_sha256"] = file_digest("Gemfile.profile.lock")
      end
      metadata["setup_strategy"] = options[:setup_strategy] if options[:setup_strategy]
      metadata["factory_strategy"] = options[:factory_strategy] if options[:factory_strategy]
      raise Error, "PostgreSQL not available. Run bin/setup first." if !%w[unit synthetic-unit].include?(options[:workload]) && metadata["postgres"].nil?
      run_id = options[:run_id] || "#{Time.now.utc.strftime('%Y%m%dT%H%M%S')}-#{options[:profile]}-#{SecureRandom.hex(3)}"
      raise Error, "Invalid run ID" unless run_id.match?(/\A[a-zA-Z0-9][a-zA-Z0-9_-]{0,127}\z/)
      base = File.join(ROOT, "benchmarks/results")
      FileUtils.mkdir_p(base)
      directory = File.join(base, run_id)
      Dir.mkdir(directory)
      manifest = { "format_version" => 1, "created_at" => Time.now.utc.iso8601,
        "options" => options.transform_keys(&:to_s), "workload_sha256" => workload_digest,
        "environment" => metadata, "samples" => [], "status" => "running" }
      write_results(directory, manifest)
      puts "Results: #{directory}"
      options[:warmup].times do |index|
        sample = run_sample(directory, "warmup-#{index + 1}", options).merge("phase" => "warmup")
        manifest["samples"] << sample
        write_results(directory, manifest)
        puts "#{sample['label']}: #{sample['wall_seconds'].round(3)} s, valid=#{sample['valid']}"
        break unless sample["valid"]
      end
      unless manifest["samples"].any? { |s| !s["valid"] }
        options[:runs].times do |index|
          sample = run_sample(directory, "run-#{index + 1}", options).merge("phase" => "measured")
          manifest["samples"] << sample
          write_results(directory, manifest)
          puts "#{sample['label']}: #{sample['wall_seconds'].round(3)} s, valid=#{sample['valid']}"
          break unless sample["valid"]
        end
      end
      measured = manifest["samples"].select { |s| s["phase"] == "measured" }
      counts = manifest["samples"].map { |s| s.dig("rspec_summary", "example_count") }.uniq
      ids = manifest["samples"].map { |s| s["example_ids_sha256"] }.uniq
      complete = measured.size == options[:runs] && manifest["samples"].all? { |s| s["valid"] } && counts.size == 1 && ids.size == 1
      manifest["status"] = complete ? "passed" : "failed"
      manifest["statistics"] = complete ? statistics(measured.map { |s| s["wall_seconds"] }) : {}
      if complete && options[:yjit]
        metrics = %w[allocated_objects gc_count minor_gc_count major_gc_count gc_seconds peak_rss_kib rails_require_seconds spec_helper_to_suite_end_seconds]
        manifest["runtime_statistics"] = metrics.to_h do |key|
          values = measured.map { |sample| sample.dig("runtime", key) }
          [key, values.all? { |value| value.is_a?(Numeric) } ? statistics(values) : nil]
        end
      end
      manifest["example_count"] = counts.first if complete
      manifest["example_ids_sha256"] = ids.first if complete
      write_results(directory, manifest)
      puts JSON.pretty_generate(manifest["statistics"])
      puts "Status: #{manifest['status']}"
      complete ? 0 : 1
    end

    def compare(baseline, candidate)
      unless [baseline, candidate].all? { |r| r["format_version"] == 1 && r["status"] == "passed" }
        raise Error, "Both results must be complete successful runs"
      end
      keys = %w[workload seed runs warmup examples]
      unless keys.all? { |k| baseline.dig("options", k) == candidate.dig("options", k) } &&
          baseline["workload_sha256"] == candidate["workload_sha256"] && baseline["example_count"] == candidate["example_count"] && baseline["example_ids_sha256"] == candidate["example_ids_sha256"]
        raise Error, "Incompatible workloads, seeds, repetitions or test fingerprints"
      end
      old = baseline.dig("statistics", "median")
      new = candidate.dig("statistics", "median")
      raise Error, "Invalid timing statistics" unless old.is_a?(Numeric) && new.is_a?(Numeric) && old.positive? && new.positive?
      if baseline.dig("options", "workload") == "synthetic-factory-strategies"
        [baseline, candidate].each do |result|
          strategy = result.dig("options", "factory_strategy")
          unless %w[create build build_stubbed].include?(strategy) && strategy == result.dig("environment", "factory_strategy")
            raise Error, "Missing or mismatched factory strategy evidence"
          end
        end
      end
      if baseline.dig("options", "workload") == "synthetic-persisted-setup"
        [baseline, candidate].each do |result|
          strategy = result.dig("options", "setup_strategy")
          unless %w[per_example shared_graph yaml_fixtures].include?(strategy) && strategy == result.dig("environment", "setup_strategy")
            raise Error, "Missing or mismatched persisted setup strategy evidence"
          end
        end
      end
      if baseline.dig("options", "workload") == "synthetic-testprof-recipes"
        pair = [baseline, candidate].map { |result| result.dig("options", "recipe_strategy") }
        unless [%w[let_per_example let_it_be], %w[explicit_associations factory_default]].include?(pair) &&
            [baseline, candidate].all? { |result| result.dig("options", "recipe_strategy") == result.dig("environment", "recipe_strategy") } &&
            baseline.dig("environment", "recipe_lock_sha256") &&
            baseline.dig("environment", "recipe_lock_sha256") == candidate.dig("environment", "recipe_lock_sha256")
          raise Error, "Incompatible recipe comparison"
        end
      end
      if baseline.dig("options", "yjit") || candidate.dig("options", "yjit")
        [baseline, candidate].each do |result|
          mode = result.dig("options", "yjit")
          unless %w[on off].include?(mode) && mode == result.dig("environment", "requested_yjit") &&
              result.fetch("samples", []).any? &&
              result["samples"].all? { |sample| sample.dig("runtime", "yjit_enabled") == (mode == "on") }
            raise Error, "Missing actual RSpec YJIT evidence"
          end
        end
      end
      if baseline.dig("options", "tuning") || candidate.dig("options", "tuning")
        [baseline, candidate].each do |result|
          name = result.dig("options", "tuning")
          arm = result.dig("options", "tuning_arm")
          unless name == result.dig("environment", "tuning") && arm == result.dig("environment", "tuning_arm") &&
              result.fetch("samples", []).any? &&
              result["samples"].all? { |sample| RuntimeTuning.evidence_valid?(name, arm, sample.dig("runtime", "tuning_evidence"), jemalloc_path: result.dig("options", "jemalloc_path")) }
            raise Error, "Missing actual runtime tuning evidence"
          end
        end
      end
      changes = (baseline.fetch("environment").keys | candidate.fetch("environment").keys).filter_map do |key|
        a, b = baseline["environment"][key], candidate["environment"][key]
        [key, { "baseline" => a, "candidate" => b }] unless a == b
      end.to_h
      { "baseline_median_seconds" => old, "candidate_median_seconds" => new,
        "speedup" => old.to_f / new, "time_reduction_percent" => (1 - new.to_f / old) * 100,
        "environment_differences" => changes,
        "warning" => "Inspect environment differences and change one factor at a time; comparison does not establish causality." }
    end

    def main(argv)
      require "optparse"
      case argv.shift
      when "run" then run(argv)
      when "compare"
        raise Error, "Usage: bin/benchmark compare BASELINE/result.json CANDIDATE/result.json" unless argv.size == 2
        puts JSON.pretty_generate(compare(*argv.map { |path| JSON.parse(File.read(path)) }))
        0
      when "--help", "-h", nil
        puts "Usage: bin/benchmark run --help\n       bin/benchmark compare BASELINE/result.json CANDIDATE/result.json"
        0
      else
        raise Error, "Unknown command; run bin/benchmark --help"
      end
    rescue Error, OptionParser::ParseError, JSON::ParserError, SystemCallError => error
      warn "Error: #{error.message}"
      1
    end
  end
end

exit Testbench::Benchmark.main(ARGV) if $PROGRAM_NAME == __FILE__
