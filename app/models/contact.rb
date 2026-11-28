class Contact < ApplicationRecord
  belongs_to :company
  validates :name, :email, presence: true
  validates :email, uniqueness: { scope: :company_id }, format: { with: URI::MailTo::EMAIL_REGEXP }
end
