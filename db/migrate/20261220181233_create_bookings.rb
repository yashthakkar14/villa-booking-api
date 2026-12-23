class CreateBookings < ActiveRecord::Migration[8.1]
  def change
    enable_extension "btree_gist"

    create_table :bookings do |t|
      t.references :villa, null: false, foreign_key: true, index: false
      t.references :coupon, foreign_key: true
      t.bigint :user_id, null: false
      t.date :check_in, null: false
      t.date :check_out, null: false
      t.integer :guests, null: false
      t.decimal :subtotal, precision: 10, scale: 2, null: false
      t.decimal :discount, precision: 10, scale: 2, null: false, default: 0
      t.decimal :gst, precision: 10, scale: 2, null: false
      t.decimal :total, precision: 10, scale: 2, null: false

      t.timestamps

      # No two bookings of the same villa may share a night; check-out day is not a night of the stay.
      t.exclusion_constraint "villa_id WITH =, daterange(check_in, check_out, '[)') WITH &&", using: :gist, name: "bookings_no_overlap"
      t.check_constraint "check_out > check_in", name: "bookings_check_out_after_check_in"
      t.check_constraint "guests > 0", name: "bookings_guests_positive"
      t.check_constraint "discount >= 0 AND discount <= subtotal", name: "bookings_discount_within_subtotal"
      t.check_constraint "gst >= 0", name: "bookings_gst_not_negative"
      t.check_constraint "total = subtotal - discount + gst", name: "bookings_total_adds_up"
    end
  end
end
