class CustomFieldDefinition < ApplicationRecord
  TYPES = %w[text integer boolean].freeze

  belongs_to :organization
  normalizes :key, with: ->(key) { key.strip.downcase }
  validates :key, presence: true, length: { maximum: 40 }, format: { with: /\A[a-z][a-z0-9_]*\z/ }, uniqueness: { scope: :organization_id }
  validates :label, presence: true, length: { maximum: 80 }
  validates :field_type, inclusion: { in: TYPES }
  validate :immutable_identity, on: :update

  def accepts?(value)
    case field_type
    when "text" then value.is_a?(String) && value.length <= 500
    when "integer" then value.is_a?(Integer) && value.between?(-2**63, 2**63 - 1)
    when "boolean" then value == true || value == false
    else false
    end
  end

  private

  def immutable_identity
    if will_save_change_to_key? || will_save_change_to_field_type? || will_save_change_to_organization_id?
      errors.add(:base, "Field key, type and organization cannot change")
    end
  end
end
