class CreateBookmarks < ActiveRecord::Migration[8.1]
  def change
    create_table :bookmarks do |t|
      # The unique index below starts with book_id, so it also serves book_id lookups.
      t.references :book, null: false, foreign_key: true, index: false
      t.string :location, null: false
      t.string :label, null: false
      t.integer :progress, null: false, default: 0
      t.text :note
      t.timestamps

      t.index [ :book_id, :location ], unique: true
      t.check_constraint "length(location) <= 1000", name: "bookmarks_location_length"
      t.check_constraint "length(label) <= 255", name: "bookmarks_label_length"
      t.check_constraint "length(note) <= 1000", name: "bookmarks_note_length"
      t.check_constraint "progress BETWEEN 0 AND 100", name: "bookmarks_progress_range"
    end
  end
end
