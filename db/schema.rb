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

ActiveRecord::Schema[8.1].define(version: 2026_11_28_000006) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "activities", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.string "kind", default: "note", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "created_at"], name: "index_activities_on_company_id_and_created_at"
    t.index ["company_id"], name: "index_activities_on_company_id"
  end

  create_table "audit_events", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "company_id", null: false
    t.bigint "user_id"
    t.string "event_type", null: false
    t.string "subject_type", null: false
    t.bigint "subject_id", null: false
    t.jsonb "details", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id"], name: "index_audit_events_on_company_id"
    t.index ["organization_id", "created_at"], name: "index_audit_events_on_organization_id_and_created_at"
    t.index ["organization_id"], name: "index_audit_events_on_organization_id"
    t.index ["subject_type", "subject_id"], name: "index_audit_events_on_subject_type_and_subject_id"
    t.index ["user_id"], name: "index_audit_events_on_user_id"
    t.check_constraint "jsonb_typeof(details) = 'object'::text", name: "audit_events_details_object"
  end

  create_table "comments", force: :cascade do |t|
    t.bigint "note_id", null: false
    t.bigint "user_id"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["note_id"], name: "index_comments_on_note_id"
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "companies", force: :cascade do |t|
    t.string "name", null: false
    t.string "website"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "organization_id", null: false
    t.jsonb "custom_fields", default: {}, null: false
    t.index ["custom_fields"], name: "index_companies_on_custom_fields", using: :gin
    t.index ["metadata"], name: "index_companies_on_metadata", using: :gin
    t.index ["name"], name: "index_companies_on_name"
    t.index ["organization_id", "id"], name: "index_companies_on_organization_id_and_id", unique: true
    t.index ["organization_id", "name"], name: "index_companies_on_organization_id_and_name"
    t.index ["organization_id"], name: "index_companies_on_organization_id"
    t.check_constraint "jsonb_typeof(custom_fields) = 'object'::text", name: "companies_custom_fields_object"
  end

  create_table "company_tags", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "company_id", null: false
    t.bigint "tag_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "tag_id"], name: "index_company_tags_on_company_id_and_tag_id", unique: true
    t.index ["company_id"], name: "index_company_tags_on_company_id"
    t.index ["organization_id"], name: "index_company_tags_on_organization_id"
    t.index ["tag_id"], name: "index_company_tags_on_tag_id"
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

  create_table "custom_field_definitions", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "key", null: false
    t.string "label", null: false
    t.string "field_type", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "key"], name: "index_custom_field_definitions_on_organization_id_and_key", unique: true
    t.index ["organization_id"], name: "index_custom_field_definitions_on_organization_id"
    t.check_constraint "field_type::text = ANY (ARRAY['text'::character varying::text, 'integer'::character varying::text, 'boolean'::character varying::text])", name: "custom_field_definitions_valid_type"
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
    t.check_constraint "stage::text = ANY (ARRAY['prospect'::character varying::text, 'qualified'::character varying::text, 'proposal'::character varying::text, 'won'::character varying::text, 'lost'::character varying::text])", name: "deals_valid_stage"
  end

  create_table "memberships", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "user_id", null: false
    t.string "role", default: "member", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "user_id"], name: "index_memberships_on_organization_id_and_user_id", unique: true
    t.index ["organization_id"], name: "index_memberships_on_organization_id"
    t.index ["user_id"], name: "index_memberships_on_user_id"
    t.check_constraint "role::text = ANY (ARRAY['owner'::character varying::text, 'member'::character varying::text, 'viewer'::character varying::text])", name: "memberships_valid_role"
  end

  create_table "notes", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "company_id", null: false
    t.bigint "user_id"
    t.string "notable_type", null: false
    t.bigint "notable_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "created_at"], name: "index_notes_on_company_id_and_created_at"
    t.index ["company_id"], name: "index_notes_on_company_id"
    t.index ["notable_type", "notable_id"], name: "index_notes_on_notable"
    t.index ["organization_id"], name: "index_notes_on_organization_id"
    t.index ["user_id"], name: "index_notes_on_user_id"
    t.check_constraint "notable_type::text = ANY (ARRAY['Company'::character varying, 'Deal'::character varying]::text[])", name: "notes_valid_notable"
  end

  create_table "organizations", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_organizations_on_slug", unique: true
  end

  create_table "tags", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "id"], name: "index_tags_on_organization_id_and_id", unique: true
    t.index ["organization_id", "name"], name: "index_tags_on_organization_id_and_name", unique: true
    t.index ["organization_id"], name: "index_tags_on_organization_id"
  end

  create_table "task_reminders", force: :cascade do |t|
    t.bigint "task_id", null: false
    t.date "reminder_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["task_id", "reminder_on"], name: "index_task_reminders_on_task_id_and_reminder_on", unique: true
    t.index ["task_id"], name: "index_task_reminders_on_task_id"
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
    t.check_constraint "priority::text = ANY (ARRAY['low'::character varying::text, 'normal'::character varying::text, 'high'::character varying::text])", name: "tasks_valid_priority"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'completed'::character varying::text])", name: "tasks_valid_status"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "activities", "companies"
  add_foreign_key "audit_events", "companies", column: ["organization_id", "company_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "audit_events", "organizations"
  add_foreign_key "audit_events", "users", on_delete: :nullify
  add_foreign_key "comments", "notes"
  add_foreign_key "comments", "users", on_delete: :nullify
  add_foreign_key "companies", "organizations"
  add_foreign_key "company_tags", "companies", column: ["organization_id", "company_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "company_tags", "organizations"
  add_foreign_key "company_tags", "tags", column: ["organization_id", "tag_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "contacts", "companies"
  add_foreign_key "custom_field_definitions", "organizations"
  add_foreign_key "deals", "companies"
  add_foreign_key "memberships", "organizations"
  add_foreign_key "memberships", "users"
  add_foreign_key "notes", "companies", column: ["organization_id", "company_id"], primary_key: ["organization_id", "id"]
  add_foreign_key "notes", "organizations"
  add_foreign_key "notes", "users", on_delete: :nullify
  add_foreign_key "tags", "organizations"
  add_foreign_key "task_reminders", "tasks"
  add_foreign_key "tasks", "companies"
end
