class CreateBooks < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title, null: false
      t.string :author

      t.timestamps
      # SQLite ignores column limits like `limit: 255`, so lengths are enforced with CHECK constraints.
      t.check_constraint "length(title) <= 255", name: "books_title_length"
      t.check_constraint "length(author) <= 255", name: "books_author_length"
    end
  end
end
