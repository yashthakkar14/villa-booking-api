require "rails_helper"

RSpec.describe Pricing::Engine do
  let(:villa) { create(:villa, weekday_price: 8_000, weekend_price: 10_000) }
  let(:today) { Date.new(2026, 12, 20) }

  def stay(check_in = Date.new(2027, 1, 4), check_out = Date.new(2027, 1, 6), special_prices = {})
    Pricing::Stay.new(villa:, check_in:, check_out:, special_prices:)
  end

  def price(coupons, code: nil, for_stay: stay)
    described_class.call(stay: for_stay, coupons:, code:, today:)
  end

  it "uses no coupon when none applies" do
    result = price([])
    expect([ result.quote.coupon, result.quote.total, result.coupon_error ]).to eq [ nil, 18_880, nil ]
  end

  it "picks the auto-apply coupon with the lowest final price, not the biggest discount" do
    # Night 1 ₹8,000, night 2 ₹7,600. A: ₹200 off night 2 only. B: ₹300 off night 1 only.
    two_nights = stay(Date.new(2027, 1, 4), Date.new(2027, 1, 6), { Date.new(2027, 1, 5) => BigDecimal("7600") })
    a = create(:coupon, code: "SMALL", discount_type: "flat", value: 200, auto_apply: true, stay_from: Date.new(2027, 1, 5))
    b = create(:coupon, code: "BIG", discount_type: "flat", value: 300, auto_apply: true, stay_until: Date.new(2027, 1, 4))

    result = price([ b, a ], for_stay: two_nights)
    expect([ result.quote.coupon, result.quote.discount, result.quote.total ]).to eq [ a, 200, 17_210 ]
  end

  it "breaks a tie between equal final prices by the lower coupon id" do
    first = create(:coupon, discount_type: "flat", value: 500, auto_apply: true)
    second = create(:coupon, discount_type: "flat", value: 500, auto_apply: true)

    expect(price([ second, first ]).quote.coupon).to eq first
  end

  it "ignores coupons that are not auto-apply when no code is typed" do
    expect(price([ create(:coupon, value: 50) ]).quote.coupon).to be_nil
  end

  it "applies a valid typed code even when an auto-apply coupon would be cheaper" do
    typed = create(:coupon, code: "WELCOME10", value: 10)
    create(:coupon, code: "AUTO50", value: 50, auto_apply: true)

    result = price(Coupon.all, code: " welcome10 ")
    expect([ result.quote.coupon, result.coupon_error ]).to eq [ typed, nil ]
  end

  it "reports an invalid typed code and prices with the best auto-apply coupon instead" do
    create(:coupon, code: "EXPIRED5", value: 5, bookable_until: today - 1)
    auto = create(:coupon, code: "AUTO10", value: 10, auto_apply: true)

    result = price(Coupon.all, code: "EXPIRED5")
    expect([ result.quote.coupon, result.coupon_error ]).to eq [ auto, "Coupon expired on 2026-12-19" ]
  end

  it "reports a code that does not exist" do
    expect(price([], code: "NOPE").coupon_error).to eq "Coupon code not found"
  end
end
