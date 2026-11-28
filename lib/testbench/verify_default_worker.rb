require "json"

prefix, workload = ARGV
expected = { "selenium" => 15, "gherkin" => 11 }.fetch(workload)
reports = %w[selenium specdrive].to_h do |mode|
  report = JSON.parse(File.read("#{prefix}-#{mode}.rspec.json"))
  examples = report.fetch("examples")
  summary = report.fetch("summary")
  abort "#{mode}: failed or incomplete suite" unless examples.size == expected &&
    examples.all? { |example| example["status"] == "passed" } &&
    summary["failure_count"] == 0 && summary["pending_count"] == 0 &&
    summary.fetch("errors_outside_of_examples_count", 0) == 0
  evidence = File.readlines("#{prefix}-#{mode}.browser.jsonl").map { |line| JSON.parse(line) }
  ids = examples.map { |e| e.fetch("id") }.sort
  abort "#{mode}: invalid example evidence" unless ids.uniq.size == expected &&
    evidence.map { |row| row.fetch("id") }.sort == ids
  driver = mode == "selenium" ? "selenium_chrome_headless" : "specdrive"
  klass = mode == "selenium" ? "Capybara::Selenium::Driver" : "Specdrive::CapybaraAdapter::Driver"
  abort "#{mode}: wrong driver" unless evidence.all? { |row| row["driver"] == driver && row["class"] == klass }
  if mode == "specdrive"
    abort "Default reuse not active" unless evidence.all? do |row|
      d = row.fetch("diagnostics")
      d["reuse_worker_mode"] == "auto" && d["worker_reusable"] == true &&
        d["worker_started"] == true && d["engine"] == "jsdom31" &&
        row["worker_pid"].is_a?(Integer) && row["worker_pid"] > 0 &&
        d["worker_pid"] == row["worker_pid"]
    end
    pids = evidence.map { |row| row.fetch("worker_pid") }.uniq
    abort "Expected one actual Node worker; got #{pids.inspect}" unless pids.size == 1
    puts "#{workload}: #{expected} examples, one persistent Node PID #{pids.first}"
  end
  [mode, ids]
end
abort "Scenario mismatch" unless reports["selenium"] == reports["specdrive"]
puts "#{workload}: default worker compatibility passed"
