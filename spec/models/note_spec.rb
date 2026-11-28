require "rails_helper"

RSpec.describe Note do
  it("requires a body") { expect(build(:note, body: "")).not_to be_valid }
  it("limits body length") { expect(build(:note, body: "x" * 5001)).not_to be_valid }

  it "belongs to a company" do
    note = create(:note)
    expect(note.notable).to eq(note.company)
    expect(note.organization).to eq(note.company.organization)
  end

  it "may reference a deal in the same company" do
    deal = create(:deal)
    note = create(:note, company: deal.company, notable: deal)
    expect(note.reload.notable).to eq(deal)
  end

  it "rejects a deal from another company even within the same organization" do
    company = create(:company)
    other = create(:company, organization: company.organization)
    expect(build(:note, company: company, notable: create(:deal, company: other))).not_to be_valid
  end

  it "rejects a mismatched organization" do
    expect(build(:note, organization: create(:organization))).not_to be_valid
  end

  it "rejects unsupported polymorphic targets" do
    expect(build(:note, notable: create(:contact))).not_to be_valid
  end

  it "deletes comments with the note" do
    note = create(:note)
    comment = create(:comment, note: note)
    note.destroy!
    expect(Comment.exists?(comment.id)).to be(false)
  end

  it "deletes deal notes when the deal is deleted" do
    deal = create(:deal)
    note = create(:note, company: deal.company, notable: deal)
    deal.destroy!
    expect(described_class.exists?(note.id)).to be(false)
  end

  it "preserves notes after author deletion" do
    note = create(:note)
    note.user.destroy!
    expect(note.reload.user_id).to be_nil
  end

  it "enforces organization/company ownership at the database level" do
    note = create(:note)
    foreign = create(:organization)
    expect do
      described_class.transaction(requires_new: true) do
        described_class.insert_all!([note.attributes.except("id").merge("organization_id" => foreign.id)])
      end
    end.to raise_error(ActiveRecord::InvalidForeignKey)
  end
end
