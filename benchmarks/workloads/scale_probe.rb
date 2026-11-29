require_relative "../../spec/rails_helper"

module TestbenchScaleProbe
  module_function

  def memory(pid)
    File.read("/proc/#{pid}/status").scan(/^(VmRSS|VmHWM):\s+(\d+) kB$/).to_h.transform_values(&:to_i)
  end

  module ResetObserver
    def reset!
      result = super
      row = @testbench_post_reset_row
      if row
        @testbench_post_reset_row = nil
        state = diagnostics
        raise "Worker replaced during reset" unless state.fetch(:worker_reusable) &&
          state.fetch(:worker_started) && state.fetch(:worker_pid) == row.fetch("node_pid")
        row["worker_memory"] = worker.dom_command("memory_state")
        File.open(ENV.fetch("TESTBENCH_SCALE_POST_RESET_REPORT"), "a") { |file| file.puts(JSON.generate(row)) }
        if ENV["TESTBENCH_SCALE_GC_REPORT"] && TestbenchScaleProbe.gc_due?(row.fetch("ordinal"))
          gc_started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
          gc_state = worker.dom_command("diagnostic_collect_garbage")
          elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - gc_started
          gc_row = row.merge("worker_memory" => gc_state, "gc_command_seconds" => elapsed)
          File.open(ENV.fetch("TESTBENCH_SCALE_GC_REPORT"), "a") { |file| file.puts(JSON.generate(gc_row)) }
        end
      end
      result
    end

    def testbench_observe_reset(row)
      raise "Previous sampled reset missing" if @testbench_post_reset_row
      @testbench_post_reset_row = row
    end
  end

  def gc_due?(ordinal)
    interval = Integer(ENV.fetch("TESTBENCH_SCALE_GC_INTERVAL", "25"))
    limit = Integer(ENV.fetch("TESTBENCH_EXAMPLES"))
    ordinal == 1 || ordinal == limit || (ordinal % interval).zero?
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
    if ENV["TESTBENCH_SCALE_POST_RESET_REPORT"]
      driver.singleton_class.prepend(ResetObserver) unless driver.is_a?(ResetObserver)
      driver.testbench_observe_reset(row.slice("ordinal", "id", "node_pid", "ruby_pid"))
    end
  end
end

RSpec.configure do |config|
  config.after(:each, js: true) do |example|
    TestbenchScaleProbe.capture(example)
  end
end
