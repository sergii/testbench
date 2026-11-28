require "rails_helper"

RSpec.describe "Note documents" do
  def attach(note, data:, filename:, content_type:)
    note.document.attach(io: StringIO.new(data), filename: filename, content_type: content_type, identify: false)
  end

  it "accepts a small text document" do
    note = build(:note)
    attach(note, data: "Synthetic document", filename: "note.txt", content_type: "text/plain")
    expect(note).to be_valid
    expect(note.document.blob.byte_size).to eq(18)
  end

  it "rejects unsupported types" do
    note = build(:note)
    attach(note, data: "<script>test</script>", filename: "note.html", content_type: "text/html")
    expect(note).not_to be_valid
  end

  it "rejects oversized files" do
    note = build(:note)
    attach(note, data: "x" * (Note::MAX_ATTACHMENT_SIZE + 1), filename: "big.txt", content_type: "text/plain")
    expect(note).not_to be_valid
  end
end
