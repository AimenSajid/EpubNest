class DropLinks < ActiveRecord::Migration[8.1]
  # The full definition makes it reversible: a rollback recreates the table empty.
  def change
    drop_table :links do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :title, null: false
      t.string :url, null: false
      t.text :note
      t.boolean :read, null: false, default: false

      t.timestamps
      t.index %i[ user_id url ], unique: true
      t.check_constraint "length(title) <= 255", name: "links_title_length"
      t.check_constraint "length(url) <= 2048", name: "links_url_length"
      t.check_constraint "length(note) <= 1000", name: "links_note_length"
    end
  end
end
