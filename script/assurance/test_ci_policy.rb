require "yaml"

root = File.expand_path("../..", __dir__)
workflows = File.join(root, ".github", "workflows")
load_workflow = ->(name) { YAML.safe_load_file(File.join(workflows, "#{name}.yml"), aliases: true) }
needs = ->(job) { Array(job.fetch("needs", [])) }
check = ->(condition, message) { abort("CI policy violation: #{message}") unless condition }

jobs = load_workflow.call("ci").fetch("jobs")
expected = {
  "lint" => [], "requirements" => ["lint"], "documentation" => ["lint"],
  "dependencies" => %w[requirements documentation], "unit" => ["dependencies"],
  "architecture" => ["unit"], "delivery" => ["unit"],
  "verification" => %w[architecture delivery], "baseline" => ["verification"]
}
expected.each do |name, dependencies|
  check.call(needs.call(jobs.fetch(name)).sort == dependencies.sort, "wrong dependencies for #{name}")
end
gate = jobs.fetch("gate")
check.call(needs.call(gate).sort == expected.keys.sort, "aggregate gate must cover every required stage")
check.call(gate.fetch("if").include?("always()"), "aggregate gate must evaluate failed or skipped stages")
check.call(gate.fetch("steps").first.fetch("run").include?('!= "success"'), "aggregate gate must fail closed")
check.call(jobs.fetch("unit").fetch("steps").last.fetch("run").include?("--fail-fast"), "unit fail-fast missing")

verification = load_workflow.call("04-software-verification").fetch("jobs")
check.call(needs.call(verification.fetch("iv-rspec")).empty?, "non-JavaScript must run first")
check.call(needs.call(verification.fetch("bv-gherkin")) == ["iv-rspec"], "Gherkin must follow non-JavaScript")
check.call(needs.call(verification.fetch("bv-browser")) == ["bv-gherkin"], "Selenium must follow Gherkin")
verification.each_value do |job|
  command = job.fetch("steps").find { |step| step["name"] == "Execute check" }.fetch("run")
  check.call(command.include?("--fail-fast"), "RSpec fail-fast missing")
end

Dir.glob(File.join(workflows, "*.yml")).each do |path|
  name = File.basename(path, ".yml")
  next if name == "ci"

  workflow = load_workflow.call(name)
  triggers = workflow.fetch("on") { workflow.fetch(true) }
  automatic = triggers.keys & %w[push pull_request pull_request_target schedule workflow_run]
  if name == "browser-engine-parallel"
    check.call(automatic == ["pull_request"] && triggers.fetch("pull_request") == {"types" => ["labeled"]}, "parallel benchmark must be explicitly requested")
    preflight = workflow.fetch("jobs").fetch("preflight")
    condition = preflight.fetch("if")
    check.call(preflight.fetch("uses") == "./.github/workflows/ci.yml", "parallel benchmark must run normal CI")
    check.call(condition.include?("github.event.action == 'labeled'") && condition.include?("github.event.label.name == 'benchmark:browser-parallel'") && condition.include?("github.event.pull_request.head.repo.full_name == github.repository"), "parallel opt-in must be exact and same-repository")
    check.call(needs.call(workflow.fetch("jobs").fetch("scaling")) == ["preflight"], "parallel benchmark must wait for CI")
  else
    check.call(automatic.empty?, "#{name} starts outside CI gate")
  end
  check.call(triggers.key?("workflow_dispatch"), "#{name} must remain manually runnable")
end
puts "CI policy verified"
