class Company < ApplicationRecord
  belongs_to :organization
  has_many :contacts, dependent: :destroy
  has_many :deals, dependent: :destroy
  has_many :activities, dependent: :destroy
  has_many :tasks, dependent: :destroy
  has_many :audit_events, dependent: :destroy
  has_many :notes, dependent: :destroy

  has_many :company_tags, dependent: :destroy
  has_many :tags, through: :company_tags

  validates :name, presence: true
  validate :validate_custom_fields, if: :will_save_change_to_custom_fields?
  scope :with_custom_field, ->(key, value) { where("custom_fields @> ?", { key.to_s => value }.to_json) }
  scope :in_industry, ->(industry) { where("metadata @> ?", { industry: industry }.to_json) }
  private

  def validate_custom_fields
    unless custom_fields.is_a?(Hash)
      errors.add(:custom_fields, "must be an object")
      return
    end
    return if custom_fields.empty?
    definitions = organization&.custom_field_definitions&.index_by(&:key) || {}
    custom_fields.each do |key, value|
      definition = definitions[key]
      if !definition
        errors.add(:custom_fields, "unknown field #{key}")
      elsif !definition.accepts?(value)
        errors.add(:custom_fields, "#{definition.label} has an invalid value")
      end
    end
  end
end
