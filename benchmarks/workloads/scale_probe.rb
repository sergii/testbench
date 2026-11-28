require_relative "../../spec/rails_helper"

module TestbenchScaleProbe
  module_function

  def memory(pid)
    File.read("/proc/#{pid}/status").scan(/^(VmRSS|VmHWM):\s+(\d+) kB$/).to_h.transform_values(&:to_i)
  end

  def capture(example)
    @count = (@count || 0) + 1
    limit = Integer(ENV.fetch("TESTBENCH_EXAMPLES"))
    return unless @count == 1 || @count % 25 == 0 || @count == limit
    driver = Capybara.current_session.driver
    raise "Wrong driver" unless driver.is_a?(Specdrive::CapybaraAdapter::Driver)
    diagnostics = driver.diagnostics
    raise "Worker not reusable" unless diagnostics.fetch(:worker_reusable)
    pid = diagnostics.fetch(:worker_pid)
    row = { "ordinal" => @count, "id" => example.id, "node_pid" => pid,
      "ruby_pid" => Process.pid, "node_memory_kib" => memory(pid), "ruby_memory_kib" => memory(Process.pid) }
    if ENV["TESTBENCH_SCALE_MEMORY_STATE"] == "1"
      row["worker_memory"] = driver.worker.dom_command("memory_state")
    end
    File.open(ENV.fetch("TESTBENCH_SCALE_REPORT"), "a") { |file| file.puts(JSON.generate(row)) }
  end
end

RSpec.configure do |config|
  config.after(:each, js: true) do |example|
    TestbenchScaleProbe.capture(example)
  end
end
