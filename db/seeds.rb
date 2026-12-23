# Dates are relative to today so the demo data never expires.
# Safe to run again: existing rows are updated to today's values.
today = Date.current
new_years_eve = today.end_of_year

locations = %w[Goa Lonavala Alibaug].index_with { |name| Location.find_or_create_by!(name:) }

villas = {
  sea_breeze: { name: "Sea Breeze Villa", location: locations["Goa"], max_guests: 6, weekday_price: 6_500, weekend_price: 9_000 },
  palm_grove: { name: "Palm Grove Villa", location: locations["Goa"], max_guests: 10, weekday_price: 12_000, weekend_price: 16_000 },
  misty_hills: { name: "Misty Hills Retreat", location: locations["Lonavala"], max_guests: 4, weekday_price: 7_500, weekend_price: 8_500 },
  hilltop: { name: "Hilltop Haven", location: locations["Lonavala"], max_guests: 8, weekday_price: 9_500, weekend_price: 12_500 },
  coconut: { name: "Coconut Courtyard", location: locations["Alibaug"], max_guests: 2, weekday_price: 4_000, weekend_price: 5_500 }
}.transform_values { |attrs| Villa.find_or_initialize_by(name: attrs[:name]).tap { |villa| villa.update!(attrs) } }

{ sea_breeze: 18_000, palm_grove: 30_000, hilltop: 22_000 }.each do |key, price|
  DatePrice.find_or_initialize_by(villa: villas[key], date: new_years_eve).tap { |date_price| date_price.update!(price:) }
end

[
  { code: "WELCOME10", discount_type: "percent", value: 10, max_discount: 2_000 },
  { code: "FLAT3000", discount_type: "flat", value: 3_000, min_nights: 3 },
  { code: "LONGSTAY", discount_type: "percent", value: 12, min_nights: 5, auto_apply: true },
  { code: "GOA1500", discount_type: "flat", value: 1_500, auto_apply: true, locations: [ locations["Goa"] ] },
  { code: "NEWYEAR20", discount_type: "percent", value: 20, max_discount: 6_000,
    stay_from: new_years_eve - 3, stay_until: new_years_eve + 1 },
  { code: "HILLTOP2500", discount_type: "flat", value: 2_500, villas: [ villas[:hilltop] ] },
  { code: "EARLYBIRD8", discount_type: "percent", value: 8, bookable_from: today, bookable_until: today + 14 },
  { code: "EXPIRED5", discount_type: "percent", value: 5, bookable_from: today - 30, bookable_until: today - 1 },
  { code: "OLDCODE", discount_type: "flat", value: 1_000, active: false }
].each do |attrs|
  Coupon.find_or_initialize_by(code: attrs[:code]).tap { |coupon| coupon.update!(attrs) }
end

# Demo bookings go through the real checkout, so their prices are exactly what the API charges.
[ [ :sea_breeze, 7, 3 ], [ :misty_hills, 14, 2 ] ].each do |key, starts_in, nights|
  villa = villas[key]
  check_in = today + starts_in
  next if villa.bookings.overlapping(check_in, check_in + nights).exists?

  search = StaySearch.new({ check_in: check_in.iso8601, check_out: (check_in + nights).iso8601, guests: "2" })
  Checkout.call(user_id: 1, villa:, search:)
end
