class CreateCrm < ActiveRecord::Migration[8.1]
  def change
    create_table :companies do |t|
      t.string :name, null: false
      t.string :website
      t.jsonb :metadata, null: false, default: {}
      t.timestamps
    end
    add_index :companies, :name
    add_index :companies, :metadata, using: :gin

    create_table :contacts do |t|
      t.references :company, null: false, foreign_key: true
      t.string :name, null: false
      t.string :email, null: false
      t.string :phone
      t.timestamps
    end
    add_index :contacts, [:company_id, :email], unique: true

    create_table :deals do |t|
      t.references :company, null: false, foreign_key: true
      t.string :title, null: false
      t.bigint :amount_cents, null: false, default: 0
      t.string :stage, null: false, default: "prospect"
      t.timestamps
    end
    add_index :deals, [:company_id, :stage]
    add_check_constraint :deals, "amount_cents >= 0", name: "deals_nonnegative_amount"
    add_check_constraint :deals, "stage IN ('prospect','qualified','proposal','won','lost')", name: "deals_valid_stage"

    create_table :activities do |t|
      t.references :company, null: false, foreign_key: true
      t.string :kind, null: false, default: "note"
      t.text :body, null: false
      t.timestamps
    end
    add_index :activities, [:company_id, :created_at]
  end
end
