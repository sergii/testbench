class Activity < ApplicationRecord
  belongs_to :company
  enum :kind, { note: "note", call: "call", meeting: "meeting", email: "email" }, validate: true
  validates :body, presence: true
end
