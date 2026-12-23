require "rails_helper"

RSpec.describe Pricing::Quote do
  let(:villa) { build(:villa, weekday_price: 8_000, weekend_price: 10_000) }

  def stay(check_in, check_out, special_prices = {})
    Pricing::Stay.new(villa:, check_in: Date.parse(check_in), check_out: Date.parse(check_out), special_prices:)
  end

  def quote(stay, coupon)
    described_class.new(stay, coupon, Pricing::CouponCheck.new(coupon, stay, today: Date.new(2026, 12, 1)).eligible_nights)
  end

  it "prices a stay without a coupon" do
    result = described_class.new(stay("2027-01-07", "2027-01-09"))

    expect([ result.subtotal, result.discount, result.gst, result.total ]).to eq [ 18_000, 0, 3_240, 21_240 ]
  end

  it "prices a New Year stay: special price, stay window, cap and proportional split" do
    new_years_stay = stay("2026-12-31", "2027-01-03", { Date.new(2026, 12, 31) => BigDecimal("25000") })
    coupon = build(:coupon, value: 20, max_discount: 6_000, stay_from: Date.new(2026, 12, 28), stay_until: Date.new(2027, 1, 1))
    result = quote(new_years_stay, coupon)

    expect(result.night_prices.map { |night| [ night.price, night.discount, night.gst ] }).to eq [
      [ 25_000, BigDecimal("4285.71"), BigDecimal("3728.57") ],
      [ 10_000, BigDecimal("1714.29"), BigDecimal("1491.43") ],
      [ 10_000, 0, 1_800 ]
    ]
    expect([ result.subtotal, result.discount, result.gst, result.total ]).to eq [ 45_000, 6_000, 7_020, 46_020 ]
  end

  it "gives every discounted night the same percentage off" do
    new_years_stay = stay("2026-12-31", "2027-01-02", { Date.new(2026, 12, 31) => BigDecimal("25000") })
    result = quote(new_years_stay, build(:coupon, discount_type: "flat", value: 7_000))

    expect(result.night_prices.map { |night| (night.discount / night.price).round(4) }.uniq).to eq [ BigDecimal("0.2") ]
  end

  it "makes the shares add up to the exact discount when paise don't divide evenly" do
    result = quote(stay("2027-01-04", "2027-01-07"), build(:coupon, discount_type: "flat", value: 1_000))

    expect(result.night_prices.map(&:discount)).to eq [ BigDecimal("333.33"), BigDecimal("333.34"), BigDecimal("333.33") ]
    expect(result.discount).to eq 1_000
  end

  it "never gives a night a negative share when tiny shares round up" do
    week = stay("2027-01-03", "2027-01-10", (Date.new(2027, 1, 3)...Date.new(2027, 1, 10)).index_with { BigDecimal("7500") })
    result = quote(week, build(:coupon, discount_type: "flat", value: BigDecimal("0.05")))

    expect(result.night_prices).to all(have_attributes(discount: be_between(0, 7_500), gst_rate: BigDecimal("0.05")))
    expect(result.discount).to eq BigDecimal("0.05")
    expect(result.total).to be < described_class.new(week).total
  end

  it "decides the GST slab on the price after discount" do
    result = quote(stay("2027-01-04", "2027-01-06"), build(:coupon, discount_type: "flat", value: 1_000))

    expect(result.night_prices.map { |night| [ night.price - night.discount, night.gst_rate ] }).to eq [
      [ 7_500, BigDecimal("0.05") ], [ 7_500, BigDecimal("0.05") ]
    ]
    expect(result.total).to eq 15_750
  end

  it "caps a percent coupon at its maximum discount" do
    result = quote(stay("2027-01-04", "2027-01-06"), build(:coupon, value: 50, max_discount: 2_000))
    expect(result.discount).to eq 2_000
  end

  it "never discounts below zero" do
    result = quote(stay("2027-01-04", "2027-01-05"), build(:coupon, discount_type: "flat", value: 50_000))
    expect([ result.discount, result.gst, result.total ]).to eq [ 8_000, 0, 0 ]
  end

  context "when the stay window covers only part of the stay (Sat and Sun of a Thu-Mon stay)" do
    let(:part_stay) { stay("2027-01-07", "2027-01-11") }
    let(:window) { { stay_from: Date.new(2027, 1, 9), stay_until: Date.new(2027, 1, 12) } }

    it "gives a flat coupon its full amount, spread over the nights inside the window" do
      result = quote(part_stay, build(:coupon, discount_type: "flat", value: 3_000, **window))

      expect(result.night_prices.map(&:discount)).to eq [ 0, 0, BigDecimal("1666.67"), BigDecimal("1333.33") ]
      expect(result.discount).to eq 3_000
    end

    it "caps the discount at the nights inside the window and never touches the others" do
      result = quote(part_stay, build(:coupon, discount_type: "flat", value: 50_000, **window))

      expect(result.night_prices.map { |night| night.price - night.discount }).to eq [ 8_000, 10_000, 0, 0 ]
      expect(result.discount).to eq 18_000
    end
  end

  it "keeps total = subtotal - discount + gst exactly, as the database requires" do
    result = quote(stay("2027-01-04", "2027-01-11"), build(:coupon, value: 13, max_discount: 7_777.77))
    expect(result.total).to eq result.subtotal - result.discount + result.gst
    expect(result.night_prices.map(&:gst).all? { |gst| gst == gst.round(2) }).to be true
  end
end
