class AddTagsAndCustomFields < ActiveRecord::Migration[8.1]
  def change
    add_column :companies, :custom_fields, :jsonb, default: {}, null: false
    add_index :companies, :custom_fields, using: :gin
    add_check_constraint :companies, "jsonb_typeof(custom_fields) = 'object'", name: "companies_custom_fields_object"
    add_index :companies, [:organization_id, :id], unique: true

    create_table :tags do |t|
      t.references :organization, null: false, foreign_key: true
      t.string :name, null: false
      t.timestamps
    end
    add_index :tags, [:organization_id, :name], unique: true
    add_index :tags, [:organization_id, :id], unique: true

    create_table :company_tags do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :company, null: false
      t.references :tag, null: false
      t.timestamps
    end
    add_index :company_tags, [:company_id, :tag_id], unique: true
    add_foreign_key :company_tags, :companies, column: [:organization_id, :company_id], primary_key: [:organization_id, :id]
    add_foreign_key :company_tags, :tags, column: [:organization_id, :tag_id], primary_key: [:organization_id, :id]

    create_table :custom_field_definitions do |t|
      t.references :organization, null: false, foreign_key: true
      t.string :key, null: false
      t.string :label, null: false
      t.string :field_type, null: false
      t.timestamps
    end
    add_index :custom_field_definitions, [:organization_id, :key], unique: true
    add_check_constraint :custom_field_definitions, "field_type IN ('text','integer','boolean')", name: "custom_field_definitions_valid_type"
  end
end
