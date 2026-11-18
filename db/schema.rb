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

ActiveRecord::Schema[8.1].define(version: 2026_11_18_230000) do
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

  create_table "bookmarks", force: :cascade do |t|
    t.integer "book_id", null: false
    t.string "location", null: false
    t.string "label", null: false
    t.integer "progress", default: 0, null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id", "location"], name: "index_bookmarks_on_book_id_and_location", unique: true
    t.check_constraint "length(label) <= 255", name: "bookmarks_label_length"
    t.check_constraint "length(location) <= 1000", name: "bookmarks_location_length"
    t.check_constraint "length(note) <= 1000", name: "bookmarks_note_length"
    t.check_constraint "progress BETWEEN 0 AND 100", name: "bookmarks_progress_range"
  end

  create_table "books", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "title", null: false
    t.string "author"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "epub_checksum", null: false
    t.boolean "read", default: false, null: false
    t.string "location"
    t.integer "progress", default: 0, null: false
    t.index ["user_id", "epub_checksum"], name: "index_books_on_user_id_and_epub_checksum", unique: true
    t.check_constraint "length(author) <= 255", name: "books_author_length"
    t.check_constraint "length(epub_checksum) <= 255", name: "books_epub_checksum_length"
    t.check_constraint "length(location) <= 1000", name: "books_location_length"
    t.check_constraint "length(title) <= 255", name: "books_title_length"
    t.check_constraint "progress BETWEEN 0 AND 100", name: "books_progress_range"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "reader_font", default: "serif", null: false
    t.integer "reader_font_size", default: 100, null: false
    t.string "reader_theme", default: "system", null: false
    t.string "reader_flow", default: "paged", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.check_constraint "length(email) <= 255", name: "users_email_length"
    t.check_constraint "length(name) <= 50", name: "users_name_length"
    t.check_constraint "reader_flow IN ('paged', 'scroll')", name: "users_reader_flow_allowed"
    t.check_constraint "reader_font IN ('serif', 'sans', 'mono')", name: "users_reader_font_allowed"
    t.check_constraint "reader_font_size BETWEEN 80 AND 200", name: "users_reader_font_size_range"
    t.check_constraint "reader_theme IN ('system', 'light', 'sepia', 'dark')", name: "users_reader_theme_allowed"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "bookmarks", "books"
  add_foreign_key "books", "users"
  add_foreign_key "sessions", "users"
end
