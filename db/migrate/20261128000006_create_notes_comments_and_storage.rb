class CreateNotesCommentsAndStorage < ActiveRecord::Migration[8.1]
  def change
    create_table :notes do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :company, null: false
      t.references :user, foreign_key: { on_delete: :nullify }
      t.references :notable, polymorphic: true, null: false
      t.text :body, null: false
      t.timestamps
    end
    add_foreign_key :notes, :companies, column: [:organization_id, :company_id], primary_key: [:organization_id, :id]
    add_index :notes, [:company_id, :created_at]
    add_check_constraint :notes, "notable_type IN ('Company','Deal')", name: "notes_valid_notable"

    create_table :comments do |t|
      t.references :note, null: false, foreign_key: true
      t.references :user, foreign_key: { on_delete: :nullify }
      t.text :body, null: false
      t.timestamps
    end

    create_table :active_storage_blobs do |t|
      t.string :key, null: false
      t.string :filename, null: false
      t.string :content_type
      t.text :metadata
      t.string :service_name, null: false
      t.bigint :byte_size, null: false
      t.string :checksum
      t.datetime :created_at, null: false
      t.index :key, unique: true
    end
    create_table :active_storage_attachments do |t|
      t.string :name, null: false
      t.references :record, null: false, polymorphic: true, index: false
      t.references :blob, null: false, foreign_key: { to_table: :active_storage_blobs }
      t.datetime :created_at, null: false
      t.index [:record_type, :record_id, :name, :blob_id], unique: true, name: "index_active_storage_attachments_uniqueness"
    end
    create_table :active_storage_variant_records do |t|
      t.belongs_to :blob, null: false, index: false, foreign_key: { to_table: :active_storage_blobs }
      t.string :variation_digest, null: false
      t.index [:blob_id, :variation_digest], unique: true, name: "index_active_storage_variant_records_uniqueness"
    end
  end
end
