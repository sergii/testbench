require "rails_helper"

RSpec.describe AuditEvent do
  let(:company) { create(:company) }
  let(:attributes) { { organization: company.organization, company: company, event_type: "deal.stage_changed", subject_type: "Deal", subject_id: 1, details: { "from" => "prospect", "to" => "won" } } }

  it("persists JSONB details") { expect(described_class.create!(attributes).reload.details).to eq(attributes[:details]) }
  it("rejects an unknown event") { expect(described_class.new(attributes.merge(event_type: "unknown"))).not_to be_valid }
  it("rejects invalid subject type") { expect(described_class.new(attributes.merge(subject_type: "User"))).not_to be_valid }
  it("rejects non-object details") { expect(described_class.new(attributes.merge(details: []) )).not_to be_valid }
  it("rejects another tenant") { expect(described_class.new(attributes.merge(organization: create(:organization)))).not_to be_valid }

  it "prevents editing saved events" do
    event = described_class.create!(attributes)
    expect(event.update(details: { "to" => "lost" })).to be(false)
    expect(event.reload.details).to eq(attributes[:details])
  end

  it "enforces company ownership in PostgreSQL" do
    foreign = create(:organization)
    expect do
      described_class.transaction(requires_new: true) do
        described_class.insert_all!([attributes.except(:organization, :company).merge(organization_id: foreign.id, company_id: company.id)])
      end
    end.to raise_error(ActiveRecord::InvalidForeignKey)
  end
end
