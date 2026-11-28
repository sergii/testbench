require "spec_helper"
require_relative "../../app/services/custom_field_input"

RSpec.describe CustomFieldInput do
  let(:definition_class) do
    Struct.new(:key, :label, :field_type) do
      def accepts?(value)
        case field_type
        when "integer" then value.is_a?(Integer) && value.between?(-2**63, 2**63 - 1)
        when "boolean" then value == true || value == false
        when "text" then value.is_a?(String) && value.length <= 500
        end
      end
    end
  end
  subject(:input) do
    described_class.new([
      definition_class.new("score", "Score", "integer"),
      definition_class.new("verified", "Verified", "boolean"),
      definition_class.new("segment", "Segment", "text")
    ])
  end

  it("preserves zero and false") { expect(input.parse("score" => "0", "verified" => "false")).to eq("score" => 0, "verified" => false) }
  it("parses true") { expect(input.parse("verified" => "true")).to eq("verified" => true) }
  it("parses negative integers") { expect(input.parse("score" => "-10")).to eq("score" => -10) }
  it("omits empty fields") { expect(input.parse("score" => "", "verified" => "", "segment" => "")).to eq({}) }
  it("keeps text") { expect(input.parse("segment" => "Enterprise")).to eq("segment" => "Enterprise") }
  it("rejects unknown keys") { expect { input.parse("unknown" => "1") }.to raise_error(described_class::Invalid) }
  it("rejects nested values") { expect { input.parse("score" => ["1"]) }.to raise_error(described_class::Invalid) }
  it("rejects fractional integers") { expect { input.parse("score" => "1.5") }.to raise_error(described_class::Invalid) }
  it("rejects integer overflow") { expect { input.parse("score" => (2**63).to_s) }.to raise_error(described_class::Invalid) }
  it("rejects invalid booleans") { expect { input.parse("verified" => "yes") }.to raise_error(described_class::Invalid) }
end
