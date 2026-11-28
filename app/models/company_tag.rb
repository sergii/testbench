class CompanyTag < ApplicationRecord
  belongs_to :organization
  belongs_to :company
  belongs_to :tag

  before_validation :assign_organization
  validates :tag_id, uniqueness: { scope: :company_id }
  validate :same_organization

  private

  def assign_organization
    self.organization ||= company&.organization
  end

  def same_organization
    return unless company && tag && organization
    unless company.organization_id == organization_id && tag.organization_id == organization_id
      errors.add(:tag, "must belong to the same organization")
    end
  end
end
