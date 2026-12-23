module Pricing
  # Prices a stay with the typed coupon when it is valid; otherwise with the auto-apply coupon
  # that gives the lowest final price. An invalid typed code is reported in coupon_error.
  class Engine
    Result = Data.define(:quote, :coupon_error)

    # coupons: candidate coupons with coupon_villas and coupon_locations preloaded.
    def self.call(stay:, coupons:, code: nil, today: Date.current)
      new(stay, coupons, today).call(code)
    end

    def initialize(stay, coupons, today)
      @stay = stay
      @coupons = coupons
      @today = today
    end

    def call(code)
      return Result.new(best_auto_apply_quote, nil) if code.blank?

      typed = @coupons.find { |coupon| coupon.code == Coupon.normalize_value_for(:code, code) }
      return Result.new(best_auto_apply_quote, "Coupon code not found") unless typed

      check = CouponCheck.new(typed, @stay, today: @today)
      return Result.new(best_auto_apply_quote, check.error) unless check.ok?

      Result.new(Quote.new(@stay, typed, check.eligible_nights), nil)
    end

    private

    # Lowest final price wins (a smaller discount can win by moving a night into the 5% slab);
    # equal prices go to the lower coupon id so the choice never changes between requests.
    def best_auto_apply_quote
      quotes = @coupons.select(&:auto_apply?).filter_map do |coupon|
        check = CouponCheck.new(coupon, @stay, today: @today)
        Quote.new(@stay, coupon, check.eligible_nights) if check.ok?
      end
      quotes.min_by { |quote| [ quote.total, quote.coupon.id ] } || Quote.new(@stay)
    end
  end
end
