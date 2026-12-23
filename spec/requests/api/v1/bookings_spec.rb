require "rails_helper"

RSpec.describe "Bookings API" do
  around { |example| travel_to(Time.zone.local(2026, 12, 20, 10)) { example.run } }

  let(:goa) { create(:location, name: "Goa") }
  let(:villa) { create(:villa, location: goa, max_guests: 4, weekday_price: 8_000, weekend_price: 10_000) }
  let(:body) { { villa_id: villa.id, check_in: "2027-01-04", check_out: "2027-01-06", guests: 2 } }
  # Puma delivers a `user_id: 7` request header to Rails as HTTP_USER_ID.
  let(:user) { { "HTTP_USER_ID" => "7" } }

  def json = response.parsed_body
  def book(params = body, headers: user) = post("/api/v1/bookings", params:, headers:, as: :json)

  it "books the villa and stores the price it charged" do
    book

    expect(response).to have_http_status(:created)
    expect(json["data"]).to include(
      "villa_id" => villa.id, "user_id" => 7, "check_in" => "2027-01-04", "check_out" => "2027-01-06", "guests" => 2,
      "nights" => 2, "price_before_discount" => "16000.00", "coupon" => nil, "gst" => "2880.00", "final_price" => "18880.00"
    )
    expect(Booking.sole).to have_attributes(user_id: 7, total: 18_880)
  end

  it "charges exactly the price the listing showed" do
    create(:coupon, code: "AUTO10", value: 10, auto_apply: true)
    get "/api/v1/villas", params: body.except(:villa_id)
    listed = json["data"].first["final_price"]

    book
    expect(json.dig("data", "final_price")).to eq listed
    expect(json.dig("data", "coupon", "code")).to eq "AUTO10"
  end

  it "books with a valid typed code even if an auto-apply coupon is cheaper" do
    create(:coupon, code: "AUTO50", value: 50, auto_apply: true)
    create(:coupon, code: "FLAT500", discount_type: "flat", value: 500)

    book(body.merge(coupon_code: "flat500"))
    expect(json["data"]).to include("coupon" => { "code" => "FLAT500", "discount_type" => "flat" }, "discount" => "500.00")
  end

  it "refuses a typed code that can't be used, with the reason, instead of swapping it" do
    create(:coupon, code: "AUTO10", value: 10, auto_apply: true)
    create(:coupon, code: "EXPIRED5", value: 5, bookable_until: Date.new(2026, 12, 19))

    book(body.merge(coupon_code: "EXPIRED5"))
    expect(response).to have_http_status(:unprocessable_content)
    expect(json["error"]).to eq("code" => "invalid_coupon", "message" => "Coupon expired on 2026-12-19")
    expect(Booking.count).to eq 0
  end

  it "returns 409 when the villa is already booked for any of the nights" do
    book
    book(body.merge(check_in: "2027-01-05", check_out: "2027-01-08"), headers: { "HTTP_USER_ID" => "8" })

    expect(response).to have_http_status(:conflict)
    expect(json.dig("error", "code")).to eq "villa_unavailable"
  end

  it "allows a back-to-back booking" do
    book
    book(body.merge(check_in: "2027-01-06", check_out: "2027-01-08"))
    expect(response).to have_http_status(:created)
  end

  it "refuses a changed price instead of charging it" do
    book(body.merge(expected_total: "18000.00"))

    expect(response).to have_http_status(:conflict)
    expect(json["error"]).to include("code" => "price_changed", "details" => { "final_price" => "18880.00" })

    book(body.merge(expected_total: "18880.00"))
    expect(response).to have_http_status(:created)
  end

  it "requires a numeric user_id header" do
    book(headers: {})
    expect(response).to have_http_status(:bad_request)
    expect(json.dig("error", "code")).to eq "missing_user"

    book(headers: { "HTTP_USER_ID" => "abc" })
    expect(response).to have_http_status(:bad_request)

    book(headers: { "HTTP_USER_ID" => "9" * 30 })
    expect(response).to have_http_status(:bad_request)
  end

  it "answers a body that isn't valid JSON in the usual error shape" do
    post "/api/v1/bookings", params: "{not json", headers: user.merge("CONTENT_TYPE" => "application/json")

    expect(response).to have_http_status(:bad_request)
    expect(json["error"]).to eq("code" => "invalid_json", "message" => "The request body is not valid JSON")
  end

  it "accepts the header written as User-Id too" do
    book(headers: { "User-Id" => "9" })
    expect(json.dig("data", "user_id")).to eq 9
  end

  it "validates the booking input" do
    book(body.merge(guests: 5))
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "details", "guests")).to eq [ "exceeds villa capacity of 4" ]

    book(body.merge(check_out: "2027-01-04"))
    expect(json.dig("error", "details", "check_out")).to eq [ "must be after check-in" ]

    book(body.except(:villa_id))
    expect(json.dig("error", "details", "villa_id")).to eq [ "must be a whole number greater than 0" ]

    book(body.merge(expected_total: "lots"))
    expect(json.dig("error", "details", "expected_total")).to eq [ "must be an amount like 46020.00" ]
  end

  it "lists every problem with the input in one answer" do
    book({})
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "details").keys).to contain_exactly("check_in", "check_out", "guests", "villa_id")
  end

  it "reports booked nights before a changed price" do
    book
    book(body.merge(expected_total: "1.00"), headers: { "HTTP_USER_ID" => "8" })
    expect(response).to have_http_status(:conflict)
    expect(json.dig("error", "code")).to eq "villa_unavailable"
  end

  it "returns 404 for an unknown villa" do
    book(body.merge(villa_id: 999_999))
    expect(response).to have_http_status(:not_found)
  end

  it "rate-limits each user to 10 booking attempts a minute" do
    10.times { book(body.merge(villa_id: 999_999)) }
    expect(response).to have_http_status(:not_found)

    book
    expect(response).to have_http_status(:too_many_requests)
    expect(json.dig("error", "code")).to eq "rate_limited"
    expect(response.headers["Retry-After"]).to eq "60"

    book(headers: { "HTTP_USER_ID" => "8" })
    expect(response).to have_http_status(:created)
  end

  [ ActiveRecord::LockWaitTimeout, ActiveRecord::QueryCanceled, ActiveRecord::Deadlocked,
    ActiveRecord::ConnectionNotEstablished, ActiveRecord::ConnectionFailed ].each do |error|
    it "asks the client to retry on #{error.name.demodulize}" do
      allow(Checkout).to receive(:call).and_raise(error)

      book
      expect(response).to have_http_status(:service_unavailable)
      expect(response.headers["Retry-After"]).to eq "1"
    end
  end
end
