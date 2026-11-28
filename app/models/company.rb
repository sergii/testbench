class Company < ApplicationRecord
  belongs_to :organization
  has_many :contacts, dependent: :destroy
  has_many :deals, dependent: :destroy
  has_many :activities, dependent: :destroy
  has_many :tasks, dependent: :destroy

  validates :name, presence: true
  scope :in_industry, ->(industry) { where("metadata @> ?", { industry: industry }.to_json) }
end
