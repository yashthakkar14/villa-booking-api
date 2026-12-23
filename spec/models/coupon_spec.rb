require "rails_helper"

RSpec.describe Coupon do
  it "stores codes trimmed and uppercase so lookups ignore case" do
    create(:coupon, code: "  newyear ")
    expect(Coupon.find_by(code: "newyear")).to be_present
  end

  it "treats codes differing only in case as duplicates" do
    create(:coupon, code: "NEWYEAR")
    expect(build(:coupon, code: "newyear")).not_to be_valid
  end

  it "requires a code for every coupon, auto-apply included" do
    expect(build(:coupon, code: "  ", auto_apply: true)).not_to be_valid
  end

  it "caps percent coupons at 100 but not flat ones" do
    expect(build(:coupon, discount_type: "percent", value: 101)).not_to be_valid
    expect(build(:coupon, discount_type: "flat", value: 3_000)).to be_valid
  end

  it "allows a maximum discount only on percent coupons" do
    expect(build(:coupon, discount_type: "percent", max_discount: 2_000)).to be_valid
    expect(build(:coupon, discount_type: "flat", value: 500, max_discount: 2_000)).not_to be_valid
  end

  it "rejects an unknown discount type" do
    expect(build(:coupon, discount_type: "bogo")).not_to be_valid
  end

  it "rejects booking and stay windows that end before they start" do
    expect(build(:coupon, bookable_from: Date.new(2027, 1, 2), bookable_until: Date.new(2027, 1, 1))).not_to be_valid
    expect(build(:coupon, stay_from: Date.new(2027, 1, 2), stay_until: Date.new(2027, 1, 1))).not_to be_valid
    expect(build(:coupon, stay_from: Date.new(2027, 1, 1), stay_until: Date.new(2027, 1, 1))).to be_valid
  end

  it "is blocked by the database even when validations are skipped" do
    coupon = build(:coupon, discount_type: "percent", value: 150)
    expect { coupon.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid, /coupons_percent_at_most_100/)
  end

  it "is blocked by the database from storing a code that isn't trimmed and uppercase" do
    coupon = create(:coupon, code: "NEWYEAR")
    expect { Coupon.where(id: coupon.id).update_all("code = 'newyear'") }.to raise_error(ActiveRecord::StatementInvalid, /coupons_code_normalized/)
  end

  it "rejects targeting the same villa twice" do
    villa = create(:villa)
    coupon = create(:coupon, villas: [ villa ])

    expect(CouponVilla.new(coupon:, villa:)).not_to be_valid
  end

  it "cannot be deleted once bookings used it" do
    coupon = create(:coupon)
    create(:booking, coupon:)

    expect(coupon.destroy).to be false
    expect(coupon.errors[:base]).to be_present
  end
end
