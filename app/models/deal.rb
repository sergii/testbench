class Deal < ApplicationRecord
  belongs_to :company
  has_many :notes, as: :notable, dependent: :destroy
  enum :stage, { prospect: "prospect", qualified: "qualified", proposal: "proposal", won: "won", lost: "lost" }, validate: true
  validates :title, presence: true
  validates :amount_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :open_pipeline, -> { where(stage: %w[prospect qualified proposal]) }
end
