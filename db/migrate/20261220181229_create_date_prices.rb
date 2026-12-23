class CreateDatePrices < ActiveRecord::Migration[8.1]
  def change
    create_table :date_prices do |t|
      t.references :villa, null: false, foreign_key: true, index: false
      t.date :date, null: false
      t.decimal :price, precision: 10, scale: 2, null: false

      t.timestamps

      t.index %i[villa_id date], unique: true
      t.check_constraint "price > 0", name: "date_prices_price_positive"
    end
  end
end
