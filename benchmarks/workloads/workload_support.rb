module SyntheticWorkload
  module_function

  def example_count
    count = Integer(ENV.fetch("TESTBENCH_EXAMPLES", "100"), 10)
    raise ArgumentError, "TESTBENCH_EXAMPLES must be between 1 and 10000" unless count.between?(1, 10_000)
    count
  end
end
