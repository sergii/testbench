require "rails_helper"

RSpec.describe CompanyTag do
  let(:company) { create(:company) }
  let(:tag) { create(:tag, organization: company.organization) }

  it "assigns ownership from the company" do
    assignment = company.company_tags.create!(tag: tag)
    expect(assignment.organization_id).to eq(company.organization_id)
    expect(company.tags.reload).to contain_exactly(tag)
  end

  it "rejects duplicate assignments" do
    company.company_tags.create!(tag: tag)
    expect(company.company_tags.build(tag: tag)).not_to be_valid
  end

  it "rejects a tag from another organization" do
    assignment = company.company_tags.build(tag: create(:tag))
    expect(assignment).not_to be_valid
  end

  it "enforces tag ownership at the database layer" do
    foreign_tag = create(:tag)
    expect do
      CompanyTag.transaction(requires_new: true) do
        CompanyTag.insert_all!([{ company_id: company.id, tag_id: foreign_tag.id, organization_id: company.organization_id }])
      end
    end.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it "enforces company ownership at the database layer" do
    foreign_company = create(:company)
    expect do
      CompanyTag.transaction(requires_new: true) do
        CompanyTag.insert_all!([{ company_id: foreign_company.id, tag_id: tag.id, organization_id: tag.organization_id }])
      end
    end.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it "allows several companies to share a tag" do
    second = create(:company, organization: company.organization)
    company.company_tags.create!(tag: tag)
    second.company_tags.create!(tag: tag)
    expect(tag.companies.reload).to contain_exactly(company, second)
  end
end
