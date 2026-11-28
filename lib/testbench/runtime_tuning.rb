module Testbench
  module RuntimeTuning
    EXPERIMENTS = %w[heap_init heap_growth bootsnap jemalloc].freeze
    ARMS = %w[control candidate].freeze
    module_function

    def child_env(name, arm, directory, jemalloc_path: nil)
      raise ArgumentError, "Invalid runtime tuning arm" unless EXPERIMENTS.include?(name) && ARMS.include?(arm)
      candidate = arm == "candidate"
      env = { "TESTBENCH_TUNING" => name, "TESTBENCH_BOOTSNAP" => nil, "TESTBENCH_BOOTSNAP_CACHE" => nil }
      case name
      when "heap_init"
        env["RUBY_GC_HEAP_0_INIT_SLOTS"] = candidate ? "200000" : nil
      when "heap_growth"
        env["RUBY_GC_HEAP_GROWTH_FACTOR"] = candidate ? "2.0" : nil
      when "bootsnap"
        env["TESTBENCH_BOOTSNAP"] = candidate ? "1" : "0"
        env["TESTBENCH_BOOTSNAP_CACHE"] = File.join(directory, "bootsnap-cache")
      when "jemalloc"
        raise ArgumentError, "Missing jemalloc library" unless jemalloc_path && File.file?(jemalloc_path)
        env["LD_PRELOAD"] = candidate ? jemalloc_path : nil
      end
      env
    end

    def evidence_valid?(name, arm, evidence, jemalloc_path: nil)
      return false unless evidence.is_a?(Hash) && ARMS.include?(arm)
      candidate = arm == "candidate"
      case name
      when "heap_init"
        evidence["value"] == (candidate ? "200000" : nil) && evidence["initial_heap_0"].is_a?(Hash)
      when "heap_growth"
        evidence["value"] == (candidate ? "2.0" : nil)
      when "bootsnap"
        evidence["value"] == (candidate ? "1" : "0") && evidence["loaded"] == candidate
      when "jemalloc"
        evidence["value"] == (candidate ? jemalloc_path : nil) && evidence["jemalloc_mapped"] == candidate
      else
        false
      end
    end
  end
end
