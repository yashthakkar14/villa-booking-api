class Booking < ApplicationRecord
  belongs_to :villa
  belongs_to :coupon, optional: true

  # Same rule as the bookings_no_overlap constraint: two stays clash when they share a night.
  scope :overlapping, lambda { |check_in, check_out|
    where("daterange(check_in, check_out, '[)') && daterange(?, ?, '[)')", check_in, check_out)
  }

  validates :user_id, :check_in, :check_out, presence: true
  validates :check_out, comparison: { greater_than: :check_in, message: "must be after check-in" }, if: :check_in
  validates :guests, numericality: { only_integer: true, greater_than: 0 }
  validate :guests_within_capacity
  validate :villa_free_for_stay

  def nights
    (check_out - check_in).to_i
  end

  private

  def guests_within_capacity
    errors.add(:guests, "exceeds villa capacity of #{villa.max_guests}") if villa && guests && guests > villa.max_guests
  end

  def villa_free_for_stay
    return unless villa && check_in && check_out && check_out > check_in

    clash = villa.bookings.where.not(id: id).overlapping(check_in, check_out)
    errors.add(:base, :overlap, message: "Villa is already booked for these dates") if clash.exists?
  end
end
