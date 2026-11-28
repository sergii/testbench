class Membership < ApplicationRecord
  belongs_to :organization
  belongs_to :user
  enum :role, { owner: "owner", member: "member", viewer: "viewer" }, validate: true
  validates :user_id, uniqueness: { scope: :organization_id }

  def can_write?
    owner? || member?
  end
end
