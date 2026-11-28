class CustomFieldInput
  class Invalid < StandardError; end

  def initialize(definitions)
    @definitions = definitions.to_h { |definition| [definition.key, definition] }
  end

  def parse(values)
    raise Invalid, "Invalid field input" unless values.respond_to?(:each_pair)

    values.each_pair.each_with_object({}) do |(key, raw), result|
      definition = @definitions[key.to_s]
      raise Invalid, "Unknown custom field: #{key}" unless definition
      raise Invalid, "#{definition.label} must be a scalar" unless raw.is_a?(String)
      next if raw.empty?

      value = case definition.field_type
      when "text" then raw
      when "integer"
        raise Invalid, "#{definition.label} must be an integer" unless /\A[+-]?\d+\z/.match?(raw)
        Integer(raw, 10)
      when "boolean"
        raise Invalid, "#{definition.label} must be true or false" unless %w[true false].include?(raw)
        raw == "true"
      end

      raise Invalid, "#{definition.label} has an invalid value" unless definition.accepts?(value)
      result[key.to_s] = value
    end
  end
end
