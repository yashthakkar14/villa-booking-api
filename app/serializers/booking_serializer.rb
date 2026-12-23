# JSON for a confirmed booking: the stay and the price that was charged.
module BookingSerializer
  def self.call(booking)
    {
      id: booking.id,
      villa_id: booking.villa_id,
      user_id: booking.user_id,
      check_in: booking.check_in.iso8601,
      check_out: booking.check_out.iso8601,
      guests: booking.guests,
      nights: booking.nights,
      currency: "INR",
      price_before_discount: MoneyFormat.call(booking.subtotal),
      coupon: booking.coupon && { code: booking.coupon.code, discount_type: booking.coupon.discount_type },
      discount: MoneyFormat.call(booking.discount),
      gst: MoneyFormat.call(booking.gst),
      final_price: MoneyFormat.call(booking.total),
      created_at: booking.created_at.iso8601
    }
  end
end
