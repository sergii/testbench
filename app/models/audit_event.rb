class AuditEvent < ApplicationRecord
  belongs_to :organization
  belongs_to :company
  belongs_to :user, optional: true
  validates :event_type, inclusion: { in: %w[deal.stage_changed task.completed] }
  validates :subject_type, inclusion: { in: %w[Deal Task] }
  validates :subject_id, presence: true
  validate :same_organization
  validate :object_details
  before_update :prevent_update

  private

  def same_organization
    errors.add(:company, "must belong to the organization") if company && organization && company.organization_id != organization_id
  end

  def object_details
    errors.add(:details, "must be an object") unless details.is_a?(Hash)
  end

  def prevent_update
    errors.add(:base, "Audit events cannot be edited")
    throw :abort
  end
end
