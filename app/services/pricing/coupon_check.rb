module Pricing
  # Whether a coupon can be used for a stay, and which nights it discounts.
  class CouponCheck
    attr_reader :coupon, :eligible_nights, :error

    def initialize(coupon, stay, today:)
      @coupon = coupon
      @eligible_nights = stay.nights.select { |night| within_stay_window?(night.date) }
      @error = first_failure(stay, today)
    end

    def ok?
      error.nil?
    end

    private

    def first_failure(stay, today)
      return "Coupon is not active" unless coupon.active?
      return "Coupon can be used from #{coupon.bookable_from}" if coupon.bookable_from && today < coupon.bookable_from
      return "Coupon expired on #{coupon.bookable_until}" if coupon.bookable_until && today > coupon.bookable_until
      return "Coupon needs at least #{coupon.min_nights} nights" if coupon.min_nights && stay.nights.size < coupon.min_nights
      return "Coupon is not valid for this villa" unless coupon.targets?(stay.villa)

      "Coupon is not valid for these dates" if eligible_nights.empty?
    end

    def within_stay_window?(date)
      (coupon.stay_from.nil? || date >= coupon.stay_from) && (coupon.stay_until.nil? || date <= coupon.stay_until)
    end
  end
end
