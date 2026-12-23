class Villa < ApplicationRecord
  belongs_to :location
  has_many :bookings, dependent: :restrict_with_error
  has_many :coupon_villas, dependent: :restrict_with_error
  has_many :date_prices, dependent: :delete_all

  # Villas that fit the guests and have no booking sharing a night with the stay.
  scope :available_for, lambda { |check_in, check_out, guests|
    where(max_guests: guests..).where.not(id: Booking.overlapping(check_in, check_out).select(:villa_id))
  }

  validates :name, presence: true
  validates :max_guests, numericality: { only_integer: true, greater_than: 0 }
  validates :weekday_price, :weekend_price, numericality: { greater_than: 0 }
end
