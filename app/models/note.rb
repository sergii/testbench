class Note < ApplicationRecord
  MAX_ATTACHMENT_SIZE = 2.megabytes
  ALLOWED_CONTENT_TYPES = %w[text/plain application/pdf image/png image/jpeg].freeze

  belongs_to :organization
  belongs_to :company
  belongs_to :user, optional: true
  belongs_to :notable, polymorphic: true
  has_many :comments, dependent: :destroy
  has_one_attached :document

  validates :body, presence: true, length: { maximum: 5000 }
  validates :notable_type, inclusion: { in: %w[Company Deal] }
  validate :consistent_ownership
  validate :acceptable_document

  private

  def consistent_ownership
    return unless company && organization
    actual_company = case notable
    when Company then notable
    when Deal then notable.company
    end
    unless company.organization_id == organization_id && actual_company&.id == company_id
      errors.add(:notable, "must belong to the same company and organization")
    end
  end

  def acceptable_document
    return unless document.attached?
    blob = document.blob
    errors.add(:document, "must be at most 2 MB") if blob.byte_size > MAX_ATTACHMENT_SIZE
    errors.add(:document, "has an unsupported content type") unless ALLOWED_CONTENT_TYPES.include?(blob.content_type)
  end
end
