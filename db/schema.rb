# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_20_181235) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "btree_gist"
  enable_extension "pg_catalog.plpgsql"

  create_table "bookings", force: :cascade do |t|
    t.bigint "villa_id", null: false
    t.bigint "coupon_id"
    t.bigint "user_id", null: false
    t.date "check_in", null: false
    t.date "check_out", null: false
    t.integer "guests", null: false
    t.decimal "subtotal", precision: 10, scale: 2, null: false
    t.decimal "discount", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "gst", precision: 10, scale: 2, null: false
    t.decimal "total", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coupon_id"], name: "index_bookings_on_coupon_id"
    t.check_constraint "check_out > check_in", name: "bookings_check_out_after_check_in"
    t.check_constraint "discount >= 0::numeric AND discount <= subtotal", name: "bookings_discount_within_subtotal"
    t.check_constraint "gst >= 0::numeric", name: "bookings_gst_not_negative"
    t.check_constraint "guests > 0", name: "bookings_guests_positive"
    t.check_constraint "total = (subtotal - discount + gst)", name: "bookings_total_adds_up"
    t.exclusion_constraint "villa_id WITH =, daterange(check_in, check_out, '[)'::text) WITH &&", using: :gist, name: "bookings_no_overlap"
  end

  create_table "coupon_locations", force: :cascade do |t|
    t.bigint "coupon_id", null: false
    t.bigint "location_id", null: false
    t.index ["coupon_id", "location_id"], name: "index_coupon_locations_on_coupon_id_and_location_id", unique: true
    t.index ["location_id"], name: "index_coupon_locations_on_location_id"
  end

  create_table "coupon_villas", force: :cascade do |t|
    t.bigint "coupon_id", null: false
    t.bigint "villa_id", null: false
    t.index ["coupon_id", "villa_id"], name: "index_coupon_villas_on_coupon_id_and_villa_id", unique: true
    t.index ["villa_id"], name: "index_coupon_villas_on_villa_id"
  end

  create_table "coupons", force: :cascade do |t|
    t.string "code", null: false
    t.string "discount_type", null: false
    t.decimal "value", precision: 10, scale: 2, null: false
    t.decimal "max_discount", precision: 10, scale: 2
    t.integer "min_nights"
    t.date "bookable_from"
    t.date "bookable_until"
    t.date "stay_from"
    t.date "stay_until"
    t.boolean "auto_apply", default: false, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_coupons_on_code", unique: true
    t.check_constraint "bookable_from <= bookable_until", name: "coupons_bookable_window_ordered"
    t.check_constraint "code::text = upper(btrim(code::text)) AND code::text <> ''::text", name: "coupons_code_normalized"
    t.check_constraint "discount_type::text <> 'percent'::text OR value <= 100::numeric", name: "coupons_percent_at_most_100"
    t.check_constraint "discount_type::text = 'percent'::text OR max_discount IS NULL", name: "coupons_max_discount_only_for_percent"
    t.check_constraint "discount_type::text = ANY (ARRAY['percent'::character varying, 'flat'::character varying]::text[])", name: "coupons_discount_type_valid"
    t.check_constraint "max_discount > 0::numeric", name: "coupons_max_discount_positive"
    t.check_constraint "min_nights > 0", name: "coupons_min_nights_positive"
    t.check_constraint "stay_from <= stay_until", name: "coupons_stay_window_ordered"
    t.check_constraint "value > 0::numeric", name: "coupons_value_positive"
  end

  create_table "date_prices", force: :cascade do |t|
    t.bigint "villa_id", null: false
    t.date "date", null: false
    t.decimal "price", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["villa_id", "date"], name: "index_date_prices_on_villa_id_and_date", unique: true
    t.check_constraint "price > 0::numeric", name: "date_prices_price_positive"
  end

  create_table "locations", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_locations_on_lower_name", unique: true
  end

  create_table "villas", force: :cascade do |t|
    t.bigint "location_id", null: false
    t.string "name", null: false
    t.integer "max_guests", null: false
    t.decimal "weekday_price", precision: 10, scale: 2, null: false
    t.decimal "weekend_price", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["location_id"], name: "index_villas_on_location_id"
    t.check_constraint "max_guests > 0", name: "villas_max_guests_positive"
    t.check_constraint "weekday_price > 0::numeric AND weekend_price > 0::numeric", name: "villas_prices_positive"
  end

  add_foreign_key "bookings", "coupons"
  add_foreign_key "bookings", "villas"
  add_foreign_key "coupon_locations", "coupons", on_delete: :cascade
  add_foreign_key "coupon_locations", "locations"
  add_foreign_key "coupon_villas", "coupons", on_delete: :cascade
  add_foreign_key "coupon_villas", "villas"
  add_foreign_key "date_prices", "villas"
  add_foreign_key "villas", "locations"
end
