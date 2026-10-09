class AddReadToBooks < ActiveRecord::Migration[8.1]
  def change
    add_column :books, :read, :boolean, null: false, default: false
  end
end
