class CreateTasks < ActiveRecord::Migration[8.1]
  def change
    create_table :tasks do |t|
      t.references :company, null: false, foreign_key: true
      t.string :title, null: false
      t.date :due_on, null: false
      t.string :priority, null: false, default: "normal"
      t.string :status, null: false, default: "pending"
      t.datetime :completed_at
      t.timestamps
    end
    add_index :tasks, [:company_id, :status, :due_on]
    add_check_constraint :tasks, "priority IN ('low','normal','high')", name: "tasks_valid_priority"
    add_check_constraint :tasks, "status IN ('pending','completed')", name: "tasks_valid_status"
    add_check_constraint :tasks, "(status = 'completed') = (completed_at IS NOT NULL)", name: "tasks_completion_consistency"
  end
end
