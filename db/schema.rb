# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_28_000002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "activities", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.string "kind", default: "note", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "created_at"], name: "index_activities_on_company_id_and_created_at"
    t.index ["company_id"], name: "index_activities_on_company_id"
  end

  create_table "companies", force: :cascade do |t|
    t.string "name", null: false
    t.string "website"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["metadata"], name: "index_companies_on_metadata", using: :gin
    t.index ["name"], name: "index_companies_on_name"
  end

  create_table "contacts", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.string "name", null: false
    t.string "email", null: false
    t.string "phone"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "email"], name: "index_contacts_on_company_id_and_email", unique: true
    t.index ["company_id"], name: "index_contacts_on_company_id"
  end

  create_table "deals", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.string "title", null: false
    t.bigint "amount_cents", default: 0, null: false
    t.string "stage", default: "prospect", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "stage"], name: "index_deals_on_company_id_and_stage"
    t.index ["company_id"], name: "index_deals_on_company_id"
    t.check_constraint "amount_cents >= 0", name: "deals_nonnegative_amount"
    t.check_constraint "stage::text = ANY (ARRAY['prospect'::character varying, 'qualified'::character varying, 'proposal'::character varying, 'won'::character varying, 'lost'::character varying]::text[])", name: "deals_valid_stage"
  end

  create_table "tasks", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.string "title", null: false
    t.date "due_on", null: false
    t.string "priority", default: "normal", null: false
    t.string "status", default: "pending", null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "status", "due_on"], name: "index_tasks_on_company_id_and_status_and_due_on"
    t.index ["company_id"], name: "index_tasks_on_company_id"
    t.check_constraint "(status::text = 'completed'::text) = (completed_at IS NOT NULL)", name: "tasks_completion_consistency"
    t.check_constraint "priority::text = ANY (ARRAY['low'::character varying, 'normal'::character varying, 'high'::character varying]::text[])", name: "tasks_valid_priority"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'completed'::character varying]::text[])", name: "tasks_valid_status"
  end

  add_foreign_key "activities", "companies"
  add_foreign_key "contacts", "companies"
  add_foreign_key "deals", "companies"
  add_foreign_key "tasks", "companies"
end
