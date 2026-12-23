# Books a villa for a user at the price the pricing engine gives right now.
class Checkout
  def self.call(...)
    new(...).call
  end

  def initialize(user_id:, villa:, search:, expected_total: nil)
    @user_id = user_id
    @villa = villa
    @search = search
    @expected_total = expected_total
  end

  def call
    raise unavailable if already_booked?

    quote = priced_quote
    booking = @villa.bookings.new(
      user_id: @user_id, coupon: quote.coupon, check_in: @search.check_in, check_out: @search.check_out,
      guests: @search.guests, subtotal: quote.subtotal, discount: quote.discount, gst: quote.gst, total: quote.total
    )
    return booking if save_one_at_a_time(booking)
    raise unavailable if booking.errors.added?(:base, :overlap)

    raise InvalidParams, booking.errors.to_hash
  rescue ActiveRecord::ExclusionViolation
    # Another checkout for an overlapping stay committed first; the database refused this one.
    raise unavailable
  end

  private

  def priced_quote
    result = VillaQuotes.for([ @villa ], @search).fetch(@villa)
    # The typed code is booked or refused, never silently swapped for another coupon.
    raise ApiError.new(:unprocessable_content, "invalid_coupon", result.coupon_error) if @search.coupon_code && result.coupon_error

    if @expected_total && @expected_total != result.quote.total
      raise ApiError.new(:conflict, "price_changed", "The price is now #{MoneyFormat.call(result.quote.total)}",
                         { final_price: MoneyFormat.call(result.quote.total) })
    end
    result.quote
  end

  # Checkouts for the same villa take turns on the villa row, so clashing bookings are never inserted at the
  # same moment (Postgres would make those inserts wait on each other and can deadlock). Pricing happens
  # before the lock to keep it short; the exclusion constraint stays the guarantee for every other path.
  def save_one_at_a_time(booking)
    Booking.transaction do
      Villa.lock("FOR NO KEY UPDATE").find(@villa.id)
      booking.save
    end
  end

  # Answers a clash before the price; the insert below still checks again under the lock.
  def already_booked?
    @villa.bookings.overlapping(@search.check_in, @search.check_out).exists?
  end

  def unavailable
    ApiError.new(:conflict, "villa_unavailable", "Villa is already booked for these dates")
  end
end
