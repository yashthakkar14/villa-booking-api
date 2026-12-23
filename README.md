# Villa Booking API

Villa listing, details and checkout API with coupons and GST. Ruby 3.4.13, Rails 8.1 (API only), PostgreSQL 18, Redis 7 (used only for the checkout rate limit).

- Live API: https://villa-booking-api.onrender.com/api/v1/villas?check_in=2027-01-14&check_out=2027-01-17&guests=2
- Postman collection: https://www.postman.com/yashthakkar714-5949505/villa-booking-workspace/collection/52396870-c6bbc503-0a5c-404a-941a-9973cd298a7c

## Running the API

A deployed copy runs at https://villa-booking-api.onrender.com (for example `/api/v1/villas?check_in=2027-01-14&check_out=2027-01-17&guests=2`). It's on a free instance, so the first request after 15 idle minutes takes about a minute.

With Docker:

```bash
docker-compose up --build        # or: docker compose up --build
curl localhost:3000/up
```

The first start creates the database, runs the migrations and loads the seed data (5 villas, 9 coupons, 2 bookings; see `db/seeds.rb`). The container runs as uid 1000; if yours is different, use `UID=$(id -u) GID=$(id -g) docker-compose up --build`.

Without Docker (needs Ruby 3.4.13):

```bash
docker-compose up -d db redis    # Postgres on 5433, Redis on 6380
bundle install
bin/rails db:prepare
bin/rails server
```

Connection settings come from `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD` (or `DATABASE_URL`) and `REDIS_URL`. The defaults match `docker-compose.yml`. Production mode also needs `SECRET_KEY_BASE` and `REDIS_URL`.

## Running the tests

```bash
bundle exec rspec
# or in Docker:
docker-compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec"
```

The specs cover the pricing rules, every coupon rule, the API responses and errors, the database constraints, and parallel checkouts of the same villa.

## Endpoints

All under `/api/v1`. Amounts are strings with two decimals, in INR. The samples use the seed data; use dates in the future.

There's a [Postman collection](https://www.postman.com/yashthakkar714-5949505/villa-booking-workspace/collection/52396870-c6bbc503-0a5c-404a-941a-9973cd298a7c) with every request below. It points at `localUrl` by default; set `baseUrl` to `{{betaUrl}}` to call the deployed API. Each request has a saved local and beta response.

### `GET /villas`

Parameters: `check_in`, `check_out` (`YYYY-MM-DD`, required), `guests` (required), `coupon_code`, `sort` (`price_asc` default, or `price_desc`, by final price), `page` (default 1), `per_page` (default 20, max 50).

Villas that are booked on any night of the stay, or too small for the guests, are left out.

```bash
curl "localhost:3000/api/v1/villas?check_in=2027-01-14&check_out=2027-01-17&guests=2&coupon_code=&sort=price_asc&page=1&per_page=2"
```

```json
{
  "data": [
    {
      "id": 5,
      "name": "Coconut Courtyard",
      "location": "Alibaug",
      "max_guests": 2,
      "nights": 3,
      "currency": "INR",
      "price_before_discount": "15000.00",
      "coupon": null,
      "discount": "0.00",
      "gst": "750.00",
      "final_price": "15750.00",
      "coupon_error": null
    },
    {
      "id": 1,
      "name": "Sea Breeze Villa",
      "location": "Goa",
      "max_guests": 6,
      "nights": 3,
      "currency": "INR",
      "price_before_discount": "24500.00",
      "coupon": { "code": "GOA1500", "discount_type": "flat" },
      "discount": "1500.00",
      "gst": "3346.74",
      "final_price": "26346.74",
      "coupon_error": null
    }
  ],
  "meta": { "page": 1, "per_page": 2, "total_count": 5, "total_pages": 3 }
}
```

### `GET /villas/:id`

Same parameters as the listing, without sorting and paging. Adds the price of each night, and answers for a villa that can't be booked, with the reason.

```bash
curl "localhost:3000/api/v1/villas/1?check_in=2027-01-14&check_out=2027-01-17&guests=2&coupon_code=WELCOME10"
```

```json
{
  "data": {
    "id": 1,
    "name": "Sea Breeze Villa",
    "location": "Goa",
    "max_guests": 6,
    "nights": 3,
    "currency": "INR",
    "price_before_discount": "24500.00",
    "coupon": { "code": "WELCOME10", "discount_type": "percent" },
    "discount": "2000.00",
    "gst": "3273.98",
    "final_price": "25773.98",
    "coupon_error": null,
    "price_per_night": [
      { "date": "2027-01-14", "rate": "weekday", "price": "6500.00", "discount": "530.61", "gst_rate": "5%", "gst": "298.47" },
      { "date": "2027-01-15", "rate": "weekend", "price": "9000.00", "discount": "734.70", "gst_rate": "18%", "gst": "1487.75" },
      { "date": "2027-01-16", "rate": "weekend", "price": "9000.00", "discount": "734.69", "gst_rate": "18%", "gst": "1487.76" }
    ],
    "available": true,
    "unavailable_reason": null
  }
}
```

### `POST /bookings`

Header `user_id` (`User-Id` also works). Body: `villa_id`, `check_in`, `check_out`, `guests`, and optionally `coupon_code` and `expected_total` (the price the user was shown; the booking is refused if the price has changed since). On the deployed copy this makes a real booking; running it again returns 409.

```bash
curl -X POST localhost:3000/api/v1/bookings \
  -H "Content-Type: application/json" -H "user_id: 42" \
  -d '{"villa_id":1,"check_in":"2027-01-14","check_out":"2027-01-17","guests":2,"coupon_code":"WELCOME10","expected_total":"25773.98"}'
```

`201 Created`

```json
{
  "data": {
    "id": 3,
    "villa_id": 1,
    "user_id": 42,
    "check_in": "2027-01-14",
    "check_out": "2027-01-17",
    "guests": 2,
    "nights": 3,
    "currency": "INR",
    "price_before_discount": "24500.00",
    "coupon": { "code": "WELCOME10", "discount_type": "percent" },
    "discount": "2000.00",
    "gst": "3273.98",
    "final_price": "25773.98",
    "created_at": "2026-12-23T16:19:22+05:30"
  }
}
```

### Errors

Errors look like `{ "error": { "code": "...", "message": "...", "details": {...} } }`.

| Status | Code | When |
|---|---|---|
| 400 | `missing_user` | no valid `user_id` header |
| 400 | `invalid_json` | the body isn't valid JSON |
| 400 | `bad_request` | the URL or query string is malformed |
| 404 | `not_found` | unknown villa or route |
| 409 | `villa_unavailable` | a night of the stay is already booked |
| 409 | `price_changed` | `expected_total` doesn't match; `details.final_price` has the current price |
| 422 | `invalid_params` | bad input; `details` lists the problems by field |
| 422 | `invalid_coupon` | the typed code can't be used for this stay |
| 429 | `rate_limited` | more than 10 booking attempts a minute from one user; retry after `Retry-After` seconds |
| 503 | `busy` | a database timeout or restart; retry after `Retry-After` seconds |

## Decisions

Pricing

- The brief only names Friday and Saturday as weekend nights, so every other night, Sunday included, is charged the weekday price. A date price set for a night replaces both.
- A stay is the nights from check-in up to the night before check-out, so back-to-back bookings don't clash.
- GST is worked out per night, on the price after the discount, because the brief defines the slab by the price of a night and tax is due on what the guest pays.
- The coupon discount is split across the nights in proportion to their price, so every night gets the same percentage off and each night's slab can be decided. In the details sample, 2,000 off splits into 530.61, 734.70 and 734.69.
- Amounts are rounded half-up to the paisa. The split rounds the running total rather than each share, so the shares add up to the discount and none goes below zero. The database checks that `total = subtotal - discount + gst` on every booking.

Coupons

- The best auto-apply coupon is the one that gives the lowest final price, not the biggest discount. Because of the slab they can differ: on two 8,000 nights, 1,000 off both nights (15,750) beats 1,200 off one night (16,580). Equal prices go to the lower coupon id so the choice is stable.
- A typed code is used whenever it's valid, even if an auto-apply coupon would be cheaper, since the brief says the user books with the coupon. If it isn't valid, the listing prices the villa with the best auto-apply coupon and says why in `coupon_error`; checkout refuses it with `invalid_coupon`.
- Only one coupon applies to a booking.
- Max discount caps the discount on the whole booking, not per night. It's only allowed on percent coupons; a flat coupon already is its own cap.
- Only coupons marked auto-apply are picked automatically. Any active coupon can be typed, so a coupon can also be code-only (`WELCOME10` in the seeds).
- Codes are matched ignoring case and surrounding spaces.
- When the coupon's stay dates cover part of the stay, only those nights are discounted. A percent coupon takes its percentage of those nights; a flat coupon keeps its full amount, capped at the price of those nights.
- The minimum nights rule counts the whole stay.
- Both ends of a coupon's date windows are included, and the booking window is checked against today's date in India (`Asia/Kolkata`). Stay dates are nights: `stay_until` is the last night covered, not a check-out date.
- A coupon that lists villas and locations applies if the villa or its location is listed. A coupon that lists neither applies to every villa.

Data

- Locations have their own table, and coupons target villas and locations through two join tables, `coupon_villas` and `coupon_locations`, with foreign keys on both sides.
- A villa or location that a coupon targets can't be deleted. Otherwise the coupon would lose its target and apply to every villa.
- `date_prices` stores only the dates that have a special price.
- A booking stores its subtotal, discount, GST and total, so later price changes don't rewrite it. Money is `decimal(10,2)`.
- There's no users table; the `user_id` header is stored on the booking.
- The database enforces the same rules as the model validations (check constraints, unique indexes, foreign keys), so seeds and the console can't create bad rows.

Double booking

- An exclusion constraint on `villa_id` and `daterange(check_in, check_out)` makes Postgres refuse overlapping bookings, however they are inserted.
- Checkout also locks the villa row while it inserts. Without it, 100 parallel checkouts of the same nights against a running server hit deadlocks and some failed with 500/503 instead of 409. With it, one books and the rest get 409. `spec/services/checkout_concurrency_spec.rb` races checkouts in parallel threads to check this.
- Every connection has a 5 s statement timeout and a 3 s lock timeout, so a stuck request fails with 503 instead of piling up.

API

- Sorting by final price happens after pricing, since the price depends on the stay and the coupon. Ties are sorted by villa id so pages are stable. Special prices and coupons are loaded once for all villas, so the number of queries doesn't grow with the number of villas.
- Input is strict: dates must be exactly `YYYY-MM-DD`, guests and `villa_id` must be whole numbers, and a stay can be at most 30 nights. Check-in can be today (in India) but not in the past.
- Checkout is rate-limited to 10 attempts a minute per user (per IP without the header). The counters live in Redis so the limit holds across server processes; if Redis is down, the limit is skipped. Since the user is only a header, a client can get around it by changing `user_id`.
