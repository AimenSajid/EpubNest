class AddReaderSettingsToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :reader_font, null: false, default: "serif"
      t.integer :reader_font_size, null: false, default: 100
      t.string :reader_theme, null: false, default: "system"
      t.check_constraint "reader_font IN ('serif', 'sans', 'mono')", name: "users_reader_font_allowed"
      t.check_constraint "reader_font_size BETWEEN 80 AND 200", name: "users_reader_font_size_range"
      t.check_constraint "reader_theme IN ('system', 'light', 'dark')", name: "users_reader_theme_allowed"
    end
  end
end
