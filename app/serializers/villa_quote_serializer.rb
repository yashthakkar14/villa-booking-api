# JSON for a villa and its price.
module VillaQuoteSerializer
  module_function

  def call(villa, result, with_nights: false)
    quote = result.quote
    json = {
      id: villa.id,
      name: villa.name,
      location: villa.location.name,
      max_guests: villa.max_guests,
      nights: quote.night_prices.size,
      currency: "INR",
      price_before_discount: money(quote.subtotal),
      coupon: quote.coupon && { code: quote.coupon.code, discount_type: quote.coupon.discount_type },
      discount: money(quote.discount),
      gst: money(quote.gst),
      final_price: money(quote.total),
      coupon_error: result.coupon_error
    }
    json[:price_per_night] = quote.night_prices.map { |night_price| night_price_json(night_price) } if with_nights
    json
  end

  def night_price_json(night_price)
    {
      date: night_price.date.iso8601,
      rate: night_price.kind,
      price: money(night_price.price),
      discount: money(night_price.discount),
      gst_rate: "#{(night_price.gst_rate * 100).to_i}%",
      gst: money(night_price.gst)
    }
  end

  def money(amount)
    MoneyFormat.call(amount)
  end
end
