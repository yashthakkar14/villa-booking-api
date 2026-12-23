require "rails_helper"

RSpec.describe Pricing::CouponCheck do
  let(:goa) { create(:location, name: "Goa") }
  let(:villa) { create(:villa, location: goa) }
  let(:stay) { Pricing::Stay.new(villa:, check_in: Date.new(2027, 1, 4), check_out: Date.new(2027, 1, 7)) }
  let(:today) { Date.new(2026, 12, 20) }

  def error_for(**attrs)
    described_class.new(create(:coupon, **attrs), stay, today:).error
  end

  it "accepts a coupon with no rules" do
    expect(error_for).to be_nil
  end

  it "rejects an inactive coupon" do
    expect(error_for(active: false)).to eq "Coupon is not active"
  end

  it "checks the booking window against today, including both ends" do
    expect(error_for(bookable_from: today)).to be_nil
    expect(error_for(bookable_until: today)).to be_nil
    expect(error_for(bookable_from: today + 1)).to eq "Coupon can be used from 2026-12-21"
    expect(error_for(bookable_until: today - 1)).to eq "Coupon expired on 2026-12-19"
  end

  it "counts all nights of the stay for the minimum" do
    expect(error_for(min_nights: 3)).to be_nil
    expect(error_for(min_nights: 4)).to eq "Coupon needs at least 4 nights"
  end

  it "applies when the villa or its location is targeted" do
    expect(error_for(villas: [ villa ])).to be_nil
    expect(error_for(locations: [ goa ])).to be_nil
    expect(error_for(villas: [ create(:villa) ], locations: [ goa ])).to be_nil
    expect(error_for(villas: [ create(:villa) ])).to eq "Coupon is not valid for this villa"
  end

  it "discounts only the nights inside the stay window" do
    check = described_class.new(create(:coupon, stay_from: Date.new(2027, 1, 5)), stay, today:)
    expect(check.eligible_nights.map(&:date)).to eq [ Date.new(2027, 1, 5), Date.new(2027, 1, 6) ]
  end

  it "rejects a coupon whose stay window covers none of the nights" do
    expect(error_for(stay_until: Date.new(2027, 1, 3))).to eq "Coupon is not valid for these dates"
  end
end
