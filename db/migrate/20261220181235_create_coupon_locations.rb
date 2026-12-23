class CreateCouponLocations < ActiveRecord::Migration[8.1]
  def change
    create_table :coupon_locations do |t|
      t.references :coupon, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :location, null: false, foreign_key: true

      t.index %i[coupon_id location_id], unique: true
    end
  end
end
