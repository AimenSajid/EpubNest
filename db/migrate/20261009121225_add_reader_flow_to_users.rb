class AddReaderFlowToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :reader_flow, null: false, default: "paged"
      t.check_constraint "reader_flow IN ('paged', 'scroll')", name: "users_reader_flow_allowed"
    end
  end
end
