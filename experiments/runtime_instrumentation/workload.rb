# frozen_string_literal: true

module RuntimeInstrumentation
  class Workload
    def execute
      count = Company.in_industry("instrumentation-synthetic").count
      response = Rack::MockRequest.new(Rails.application).get("/up")
      raise "Unexpected health response: #{response.status}" unless response.status == 200

      [count, calculate(12), response.status]
    end

    def calculate(value)
      double(value) + 1
    end

    private

    def double(value)
      value * 2
    end
  end
end
