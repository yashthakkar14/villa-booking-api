class CreateCoupons < ActiveRecord::Migration[8.1]
  def change
    create_table :coupons do |t|
      t.string :code, null: false
      t.string :discount_type, null: false
      t.decimal :value, precision: 10, scale: 2, null: false
      t.decimal :max_discount, precision: 10, scale: 2
      t.integer :min_nights
      t.date :bookable_from
      t.date :bookable_until
      t.date :stay_from
      t.date :stay_until # last night covered, not a check-out date
      t.boolean :auto_apply, null: false, default: false
      t.boolean :active, null: false, default: true

      t.timestamps

      t.index :code, unique: true
      t.check_constraint "code = upper(btrim(code)) AND code <> ''", name: "coupons_code_normalized"
      t.check_constraint "discount_type IN ('percent', 'flat')", name: "coupons_discount_type_valid"
      t.check_constraint "value > 0", name: "coupons_value_positive"
      t.check_constraint "discount_type <> 'percent' OR value <= 100", name: "coupons_percent_at_most_100"
      t.check_constraint "max_discount > 0", name: "coupons_max_discount_positive"
      t.check_constraint "discount_type = 'percent' OR max_discount IS NULL", name: "coupons_max_discount_only_for_percent"
      t.check_constraint "min_nights > 0", name: "coupons_min_nights_positive"
      t.check_constraint "bookable_from <= bookable_until", name: "coupons_bookable_window_ordered"
      t.check_constraint "stay_from <= stay_until", name: "coupons_stay_window_ordered"
    end
  end
end
