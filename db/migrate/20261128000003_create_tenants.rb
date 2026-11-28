class CreateTenants < ActiveRecord::Migration[8.1]
  def up
    create_table :organizations do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.timestamps
    end
    add_index :organizations, :slug, unique: true

    create_table :users do |t|
      t.string :name, null: false
      t.string :email, null: false
      t.string :password_digest, null: false
      t.timestamps
    end
    add_index :users, :email, unique: true

    create_table :memberships do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :role, null: false, default: "member"
      t.timestamps
    end
    add_index :memberships, [:organization_id, :user_id], unique: true
    add_check_constraint :memberships, "role IN ('owner','member','viewer')", name: "memberships_valid_role"

    add_reference :companies, :organization, foreign_key: true
    # Preserve existing CRM records without depending on mutable application models.
    if select_value("SELECT EXISTS (SELECT 1 FROM companies)")
      execute <<~SQL
        INSERT INTO organizations (name, slug, created_at, updated_at)
        VALUES ('Demo Organization', 'demo', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
      SQL
      execute "UPDATE companies SET organization_id = (SELECT id FROM organizations WHERE slug = 'demo')"
    end
    change_column_null :companies, :organization_id, false
    add_index :companies, [:organization_id, :name]
  end

  def down
    remove_index :companies, [:organization_id, :name]
    remove_reference :companies, :organization, foreign_key: true
    drop_table :memberships
    drop_table :users
    drop_table :organizations
  end
end
