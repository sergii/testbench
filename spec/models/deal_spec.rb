require "rails_helper"

RSpec.describe Deal do
  it "rejects negative amounts" do
    expect(build(:deal, amount_cents: -1)).not_to be_valid
  end

  it "rejects unknown stages" do
    expect(build(:deal, stage: "unknown")).not_to be_valid
  end

  it "excludes won and lost deals from the open pipeline" do
    open_deal = create(:deal, stage: :qualified)
    create(:deal, :won)
    create(:deal, stage: :lost)
    expect(described_class.open_pipeline).to contain_exactly(open_deal)
  end

  it "rolls back updates in a failed transaction" do
    deal = create(:deal)
    described_class.transaction(requires_new: true) do
      deal.lock!
      deal.update!(stage: :won)
      raise ActiveRecord::Rollback
    end
    expect(deal.reload).to be_prospect
  end
end
