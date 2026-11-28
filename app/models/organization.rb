class Organization < ApplicationRecord
  has_many :memberships, dependent: :destroy
  has_many :users, through: :memberships
  has_many :audit_events, dependent: :destroy
  has_many :companies, dependent: :destroy
  has_many :notes
  has_many :tags, dependent: :destroy
  has_many :custom_field_definitions, dependent: :destroy
  has_many :deals, through: :companies
  has_many :tasks, through: :companies

  normalizes :slug, with: ->(value) { value.strip.downcase }
  validates :name, :slug, presence: true
  validates :slug, uniqueness: true, format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/ }
end
