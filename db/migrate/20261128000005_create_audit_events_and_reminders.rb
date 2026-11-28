class CreateAuditEventsAndReminders < ActiveRecord::Migration[8.1]
  def change
    create_table :audit_events do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :company, null: false
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string :event_type, null: false
      t.string :subject_type, null: false
      t.bigint :subject_id, null: false
      t.jsonb :details, default: {}, null: false
      t.timestamps
    end
    add_foreign_key :audit_events, :companies, column: [:organization_id, :company_id], primary_key: [:organization_id, :id]
    add_index :audit_events, [:organization_id, :created_at]
    add_index :audit_events, [:subject_type, :subject_id]
    add_check_constraint :audit_events, "jsonb_typeof(details) = 'object'", name: "audit_events_details_object"

    create_table :task_reminders do |t|
      t.references :task, null: false, foreign_key: true
      t.date :reminder_on, null: false
      t.timestamps
    end
    add_index :task_reminders, [:task_id, :reminder_on], unique: true
  end
end
