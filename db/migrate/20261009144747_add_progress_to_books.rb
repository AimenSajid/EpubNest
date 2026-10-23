class AddProgressToBooks < ActiveRecord::Migration[8.1]
  def change
    change_table :books, bulk: true do |t|
      # Where the reader stopped, as an EPUB CFI (a path to a spot in the book's text).
      t.string :location
      t.integer :progress, null: false, default: 0
      t.check_constraint "length(location) <= 1000", name: "books_location_length"
      t.check_constraint "progress BETWEEN 0 AND 100", name: "books_progress_range"
    end
  end
end
