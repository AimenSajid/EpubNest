class CreateLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :links do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :title, null: false
      t.string :url, null: false
      t.text :note
      t.boolean :read, null: false, default: false

      t.timestamps
      # One user can't save the same URL twice. Also serves user_id lookups, so references skips its own index.
      t.index %i[ user_id url ], unique: true
      # SQLite ignores column limits like `limit: 255`, so lengths are enforced with CHECK constraints.
      t.check_constraint "length(title) <= 255", name: "links_title_length"
      t.check_constraint "length(url) <= 2048", name: "links_url_length"
      t.check_constraint "length(note) <= 1000", name: "links_note_length"
    end
  end
end
