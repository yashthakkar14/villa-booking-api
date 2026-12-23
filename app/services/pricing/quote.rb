module Pricing
  # The price of one stay with at most one coupon: the price of each night and the totals.
  class Quote
    NightPrice = Data.define(:date, :kind, :price, :discount, :gst_rate, :gst)

    attr_reader :coupon, :night_prices

    def initialize(stay, coupon = nil, eligible_nights = [])
      @coupon = coupon
      shares = discount_shares(eligible_nights)
      @night_prices = stay.nights.map { |night| night_price_for(night, shares.fetch(night.date, BigDecimal("0"))) }
    end

    def subtotal = night_prices.sum(BigDecimal("0"), &:price)
    def discount = night_prices.sum(BigDecimal("0"), &:discount)
    def gst = night_prices.sum(BigDecimal("0"), &:gst)

    # The only place the final price is defined; a new charge is added here.
    def total = subtotal - discount + gst

    private

    def night_price_for(night, discount)
      taxable = night.price - discount
      rate = Gst.rate_for(taxable)
      NightPrice.new(night.date, night.kind, night.price, discount, rate, (taxable * rate).round(2, half: :up))
    end

    # Splits the coupon's discount across its nights in proportion to each night's price.
    # Rounding the running total (not each share) keeps every share between 0 and its night's price
    # and makes the shares add up exactly.
    def discount_shares(nights)
      return {} if coupon.nil? || nights.empty?

      base = nights.sum(BigDecimal("0"), &:price)
      amount = discount_amount(base)
      running_price = BigDecimal("0")
      given = BigDecimal("0")
      nights.to_h do |night|
        running_price += night.price
        upto_here = (amount * running_price / base).round(2, half: :up)
        share = upto_here - given
        given = upto_here
        [ night.date, share ]
      end
    end

    def discount_amount(base)
      amount = coupon.percent? ? (base * coupon.value / 100).round(2, half: :up) : coupon.value
      amount = [ amount, coupon.max_discount ].min if coupon.max_discount
      [ amount, base ].min
    end
  end
end
