class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :name, null: false
      t.string :email, null: false, index: { unique: true }
      t.string :password_digest, null: false

      t.timestamps
      # SQLite ignores column limits like `limit: 50`, so lengths are enforced with CHECK constraints.
      t.check_constraint "length(name) <= 50", name: "users_name_length"
      t.check_constraint "length(email) <= 255", name: "users_email_length"
    end
  end
end
