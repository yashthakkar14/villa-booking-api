class Coupon < ApplicationRecord
  # Empty villas and locations mean the coupon applies to every villa.
  has_many :coupon_villas
  has_many :villas, through: :coupon_villas
  has_many :coupon_locations
  has_many :locations, through: :coupon_locations
  has_many :bookings, dependent: :restrict_with_error

  enum :discount_type, { percent: "percent", flat: "flat" }, validate: true

  normalizes :code, with: ->(code) { code.strip.upcase }

  validates :code, presence: true, uniqueness: true
  validates :value, numericality: { greater_than: 0 }
  validates :value, numericality: { less_than_or_equal_to: 100 }, allow_nil: true, if: :percent?
  validates :max_discount, numericality: { greater_than: 0 }, allow_nil: true
  validates :max_discount, absence: { message: "only applies to percent coupons" }, if: :flat?
  validates :min_nights, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :bookable_until, comparison: { greater_than_or_equal_to: :bookable_from }, allow_nil: true, if: :bookable_from
  validates :stay_until, comparison: { greater_than_or_equal_to: :stay_from }, allow_nil: true, if: :stay_from

  # True when the villa is listed, or its location is listed, or nothing is listed.
  # Reads the join rows so preloaded coupons need no extra queries.
  def targets?(villa)
    villa_ids = coupon_villas.map(&:villa_id)
    location_ids = coupon_locations.map(&:location_id)

    (villa_ids.empty? && location_ids.empty?) || villa_ids.include?(villa.id) || location_ids.include?(villa.location_id)
  end
end
