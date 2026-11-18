class AllowSepiaReaderTheme < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :users, "reader_theme IN ('system', 'light', 'dark')", name: "users_reader_theme_allowed"
    add_check_constraint :users, "reader_theme IN ('system', 'light', 'sepia', 'dark')", name: "users_reader_theme_allowed"
  end
end
