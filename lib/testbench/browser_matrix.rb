require_relative "benchmark"
require "fileutils"
require "securerandom"

module Testbench
  module BrowserMatrix
    MODES = %w[selenium specdrive rails-jsdom].freeze
    ORDER = (MODES + MODES.reverse).freeze
    module_function

    def run(examples, runs)
      raise Benchmark::Error, "Invalid examples/runs" unless (1..10_000).cover?(examples) && (1..10).cover?(runs)
      directory = File.join(Benchmark::ROOT, "benchmarks/results", "browser-matrix-#{Time.now.utc.strftime('%Y%m%dT%H%M%S')}-#{SecureRandom.hex(4)}")
      FileUtils.mkdir_p(directory)
      %w[Gemfile.browser_matrix.lock package-lock.json].each { |file| FileUtils.cp(File.join(Benchmark::ROOT, file), directory) }
      result = { "status" => "running", "examples" => examples, "runs_per_block" => runs, "order" => ORDER,
        "environment" => Benchmark.environment.merge("node" => Benchmark.capture("node", "--version"),
          "npm" => Benchmark.capture("npm", "--version"), "matrix_lock_sha256" => Benchmark.file_digest("Gemfile.browser_matrix.lock"),
          "npm_lock_sha256" => Benchmark.file_digest("package-lock.json"), "scenario_sha256" => Benchmark.file_digest("benchmarks/browser_matrix/scenario.rb")),
        "samples" => [] }
      save = -> { File.write(File.join(directory, "result.json"), JSON.pretty_generate(result)) }
      save.call
      begin
        # A small full-success gate is required before collecting timings.
        MODES.each { |mode| sample(directory, result, mode, "gate", [examples, 3].min, false); save.call }
        ORDER.each_with_index do |mode, block|
          sample(directory, result, mode, "block-#{block + 1}-warmup", examples, false)
          runs.times { |i| sample(directory, result, mode, "block-#{block + 1}-run-#{i + 1}", examples, true); save.call }
        end
        result["statistics"] = MODES.to_h do |mode|
          values = result["samples"].select { |s| s["mode"] == mode && s["measured"] }.map { |s| s.fetch("wall_seconds") }
          [mode, Benchmark.statistics(values)]
        end
        baseline = result["statistics"]["selenium"]["median"]
        result["speedup_vs_selenium"] = result["statistics"].transform_values { |s| baseline / s.fetch("median") }
        result["status"] = "passed"
        save.call
        puts JSON.pretty_generate(result.reject { |key, _| key == "samples" })
      rescue Exception => error
        result["status"] = "failed"
        result["error"] = "#{error.class}: #{error.message}"
        save.call
        raise
      end
    end

    def sample(directory, result, mode, label, count, measured)
      prefix = "#{mode}-#{label}"
      report = File.join(directory, "#{prefix}.jsonl")
      log = File.join(directory, "#{prefix}.log")
      row = Benchmark.execute(["bundle", "exec", "ruby", "benchmarks/browser_matrix/scenario_test.rb", "--seed", "12345"],
        log_path: log, timeout: 1800, env: { "RAILS_ENV" => "test", "TESTBENCH_MATRIX_DRIVER" => mode,
          "TESTBENCH_MATRIX_EXAMPLES" => count.to_s, "TESTBENCH_MATRIX_REPORT" => report })
      row.merge!("mode" => mode, "label" => label, "measured" => measured, "report" => File.basename(report), "log" => File.basename(log))
      result["samples"] << row
      evidence = File.file?(report) ? File.readlines(report).map { |line| JSON.parse(line) } : []
      ids = (1..count).map { |i| "test_crm_case_#{i}" }.sort
      unless row["exit_status"] == 0 && !row["timed_out"] &&
          evidence.map { |e| e["id"] }.sort == ids && evidence.all? { |e| e["mode"] == mode }
        warn File.readlines(log).last(80).join
        raise Benchmark::Error, "Incomplete or failed #{prefix}"
      end
      if mode != "selenium"
        pids = evidence.map { |e| e["node_pid"] }
        raise Benchmark::Error, "Worker not persistent in #{prefix}" unless pids.uniq.size == 1 && pids.first.is_a?(Integer) && pids.first.positive?
        row["node_pid"] = pids.first
      end
      puts "#{prefix}: #{count} examples, #{row['wall_seconds'].round(3)} s"
    end
  end
end

begin
  Testbench::BrowserMatrix.run(Integer(ARGV.fetch(0, "100")), Integer(ARGV.fetch(1, "3")))
rescue Testbench::Benchmark::Error, ArgumentError => error
  warn error.message
  exit 1
end
