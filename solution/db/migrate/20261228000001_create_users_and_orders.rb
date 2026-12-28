class CreateUsersAndOrders < ActiveRecord::Migration[7.1]
  def change
    create_table :users do |t|
      t.string :name, null: false
      t.string :role, null: false
      t.timestamps
    end
    create_table :orders do |t|
      t.string :customer, null: false
      t.integer :amount_cents, null: false
      t.string :status, null: false
      t.date :created_on, null: false
      t.timestamps
    end
    add_index :orders, :created_on
  end
end
