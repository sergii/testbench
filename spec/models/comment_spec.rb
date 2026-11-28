require "rails_helper"

RSpec.describe Comment do
  it("requires a body") { expect(build(:comment, body: "")).not_to be_valid }
  it("limits body length") { expect(build(:comment, body: "x" * 2001)).not_to be_valid }

  it "preserves content after author deletion" do
    comment = create(:comment)
    comment.user.destroy!
    expect(comment.reload.user_id).to be_nil
    expect(comment.body).to be_present
  end

  it "supports multiple comments on a note" do
    note = create(:note)
    comments = create_list(:comment, 3, note: note)
    expect(note.comments.reload).to match_array(comments)
  end
end
