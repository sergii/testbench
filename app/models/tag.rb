class Tag < ApplicationRecord
  belongs_to :organization
  has_many :company_tags, dependent: :destroy
  has_many :companies, through: :company_tags

  normalizes :name, with: ->(name) { name.strip.downcase }
  validates :name, presence: true, length: { maximum: 60 }, uniqueness: { scope: :organization_id }
end
