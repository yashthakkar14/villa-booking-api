class CreateVillas < ActiveRecord::Migration[8.1]
  def change
    create_table :villas do |t|
      t.references :location, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :max_guests, null: false
      t.decimal :weekday_price, precision: 10, scale: 2, null: false
      t.decimal :weekend_price, precision: 10, scale: 2, null: false

      t.timestamps

      t.check_constraint "max_guests > 0", name: "villas_max_guests_positive"
      t.check_constraint "weekday_price > 0 AND weekend_price > 0", name: "villas_prices_positive"
    end
  end
end
