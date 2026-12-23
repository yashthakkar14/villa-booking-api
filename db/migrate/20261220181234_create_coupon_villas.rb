class CreateCouponVillas < ActiveRecord::Migration[8.1]
  def change
    create_table :coupon_villas do |t|
      t.references :coupon, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :villa, null: false, foreign_key: true

      t.index %i[coupon_id villa_id], unique: true
    end
  end
end
