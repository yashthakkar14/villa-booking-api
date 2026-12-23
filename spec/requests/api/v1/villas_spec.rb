require "rails_helper"

RSpec.describe "Villas API" do
  # Today is Sun 20 Dec 2026; the default stay is Mon 4 to Wed 6 Jan 2027 (2 weekday nights).
  around { |example| travel_to(Time.zone.local(2026, 12, 20, 10)) { example.run } }

  let(:goa) { create(:location, name: "Goa") }
  let!(:cheap) { create(:villa, name: "Cheap", location: goa, max_guests: 4, weekday_price: 5_000, weekend_price: 6_000) }
  let!(:dear) { create(:villa, name: "Dear", location: goa, max_guests: 8, weekday_price: 9_000, weekend_price: 12_000) }
  let(:stay) { { check_in: "2027-01-04", check_out: "2027-01-06", guests: 2 } }

  def json = response.parsed_body

  describe "GET /api/v1/villas" do
    it "lists available villas with the full price breakdown, cheapest first" do
      get "/api/v1/villas", params: stay

      expect(response).to have_http_status(:ok)
      expect(json["data"].first).to include(
        "name" => "Cheap", "location" => "Goa", "nights" => 2, "currency" => "INR",
        "price_before_discount" => "10000.00", "coupon" => nil, "discount" => "0.00",
        "gst" => "500.00", "final_price" => "10500.00", "coupon_error" => nil
      )
      expect(json["data"].map { |villa| villa["name"] }).to eq %w[Cheap Dear]
      expect(json["meta"]).to eq("page" => 1, "per_page" => 20, "total_count" => 2, "total_pages" => 1)
    end

    it "sorts by final price, highest first, when asked" do
      get "/api/v1/villas", params: stay.merge(sort: "price_desc")
      expect(json["data"].map { |villa| villa["name"] }).to eq %w[Dear Cheap]
    end

    it "hides villas that are too small or booked on any night of the stay" do
      create(:booking, villa: dear, check_in: Date.new(2027, 1, 5), check_out: Date.new(2027, 1, 8), guests: 2,
                       subtotal: 27_000, gst: 4_860, total: 31_860)

      get "/api/v1/villas", params: stay.merge(guests: 5)
      expect(json["data"]).to be_empty

      get "/api/v1/villas", params: stay
      expect(json["data"].map { |villa| villa["name"] }).to eq %w[Cheap]
    end

    it "still shows a villa whose booking ends on the check-in day" do
      create(:booking, villa: dear, check_in: Date.new(2027, 1, 1), check_out: Date.new(2027, 1, 4), guests: 2,
                       subtotal: 30_000, gst: 5_400, total: 35_400)

      get "/api/v1/villas", params: stay
      expect(json["data"].map { |villa| villa["name"] }).to include("Dear")
    end

    it "applies the best auto-apply coupon, and reports a typed code that does not apply" do
      create(:coupon, code: "AUTO10", value: 10, auto_apply: true)

      get "/api/v1/villas", params: stay.merge(coupon_code: "nope")
      expect(json["data"].first).to include("coupon" => { "code" => "AUTO10", "discount_type" => "percent" },
                                             "discount" => "1000.00", "coupon_error" => "Coupon code not found")
    end

    it "reports a typed code with a NUL byte as not found instead of failing" do
      get "/api/v1/villas", params: stay.merge(coupon_code: "WEL\0COME10")
      expect(response).to have_http_status(:ok)
      expect(json["data"].first["coupon_error"]).to eq "Coupon code not found"
    end

    it "applies a valid typed code" do
      create(:coupon, code: "FLAT500", discount_type: "flat", value: 500)

      get "/api/v1/villas", params: stay.merge(coupon_code: "flat500")
      expect(json["data"].first).to include("coupon" => { "code" => "FLAT500", "discount_type" => "flat" }, "final_price" => "9975.00")
    end

    it "paginates after sorting by price" do
      get "/api/v1/villas", params: stay.merge(per_page: 1, page: 2)

      expect(json["data"].map { |villa| villa["name"] }).to eq %w[Dear]
      expect(json["meta"]).to eq("page" => 2, "per_page" => 1, "total_count" => 2, "total_pages" => 2)
    end

    it "uses the same number of queries for 2 villas and for 12" do
      count_queries = lambda do
        queries = 0
        counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" }
        ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get "/api/v1/villas", params: stay }
        queries
      end

      before = count_queries.call
      create_list(:villa, 10, location: goa)
      expect(count_queries.call).to eq before
    end

    {
      "a missing check-in" => [ { check_in: nil }, "check_in", "must be a date in YYYY-MM-DD format" ],
      "a badly formatted date" => [ { check_in: "04/01/2027" }, "check_in", "must be a date in YYYY-MM-DD format" ],
      "a timestamp instead of a date" => [ { check_in: "2027-01-04T23:30:00Z" }, "check_in", "must be a date in YYYY-MM-DD format" ],
      "a compact date" => [ { check_in: "20270104" }, "check_in", "must be a date in YYYY-MM-DD format" ],
      "a check-in in the past" => [ { check_in: "2026-12-19" }, "check_in", "can't be in the past" ],
      "a check-out on the check-in day" => [ { check_out: "2027-01-04" }, "check_out", "must be after check-in" ],
      "a stay over 30 nights" => [ { check_out: "2027-02-04" }, "check_out", "can be at most 30 nights after check-in" ],
      "zero guests" => [ { guests: 0 }, "guests", "must be a whole number greater than 0" ],
      "fractional guests" => [ { guests: "2.5" }, "guests", "must be a whole number greater than 0" ],
      "an unknown sort" => [ { sort: "name" }, "sort", "must be one of: price_asc, price_desc" ],
      "a page size over 50" => [ { per_page: 51 }, "per_page", "can be at most 50" ],
      "page zero" => [ { page: 0 }, "page", "must be a whole number greater than 0" ],
      "a page number too large to be real" => [ { page: "9" * 30 }, "page", "must be a whole number greater than 0" ]
    }.each do |description, (override, field, message)|
      it "rejects #{description} with 422" do
        get "/api/v1/villas", params: stay.merge(override)

        expect(response).to have_http_status(:unprocessable_content)
        expect(json.dig("error", "code")).to eq "invalid_params"
        expect(json.dig("error", "details", field)).to include(message)
      end
    end

    it "answers 503 with Retry-After while the database is unreachable" do
      allow(Villa).to receive(:available_for).and_raise(ActiveRecord::ConnectionNotEstablished)

      get "/api/v1/villas", params: stay
      expect(response).to have_http_status(:service_unavailable)
      expect(response.headers["Retry-After"]).to eq "1"
    end

    it "allows checking in today" do
      get "/api/v1/villas", params: stay.merge(check_in: "2026-12-20")
      expect(response).to have_http_status(:ok)
    end

    it "uses today's date in India, which can be a day ahead of UTC" do
      travel_back
      travel_to(Time.utc(2026, 12, 20, 19, 0)) # 00:30 on 21 Dec in India

      get "/api/v1/villas", params: stay.merge(check_in: "2026-12-21")
      expect(response).to have_http_status(:ok)

      get "/api/v1/villas", params: stay.merge(check_in: "2026-12-20")
      expect(json.dig("error", "details", "check_in")).to eq [ "can't be in the past" ]
    end
  end

  describe "GET /api/v1/villas/:id" do
    it "shows the price of each night" do
      create(:date_price, villa: cheap, date: Date.new(2027, 1, 5), price: 9_000)

      get "/api/v1/villas/#{cheap.id}", params: stay

      expect(response).to have_http_status(:ok)
      expect(json["data"]).to include("name" => "Cheap", "final_price" => "15870.00", "available" => true, "unavailable_reason" => nil)
      expect(json.dig("data", "price_per_night")).to eq [
        { "date" => "2027-01-04", "rate" => "weekday", "price" => "5000.00", "discount" => "0.00", "gst_rate" => "5%", "gst" => "250.00" },
        { "date" => "2027-01-05", "rate" => "special", "price" => "9000.00", "discount" => "0.00", "gst_rate" => "18%", "gst" => "1620.00" }
      ]
    end

    it "still prices a booked or too-small villa, and says why it can't be booked" do
      get "/api/v1/villas/#{cheap.id}", params: stay.merge(guests: 6)
      expect(json["data"]).to include("available" => false, "unavailable_reason" => "Villa fits at most 4 guests", "final_price" => "10500.00")

      create(:booking, villa: cheap, check_in: Date.new(2027, 1, 5), check_out: Date.new(2027, 1, 6), guests: 2,
                       subtotal: 5_000, gst: 250, total: 5_250)
      get "/api/v1/villas/#{cheap.id}", params: stay
      expect(json["data"]).to include("available" => false, "unavailable_reason" => "Villa is already booked for these dates")
    end

    it "returns 404 for an unknown villa" do
      get "/api/v1/villas/0", params: stay

      expect(response).to have_http_status(:not_found)
      expect(json).to eq("error" => { "code" => "not_found", "message" => "Villa not found" })
    end

    it "rejects invalid dates with 422" do
      get "/api/v1/villas/#{cheap.id}", params: stay.merge(check_out: "2027-01-01")
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
