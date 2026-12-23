class CouponLocation < ApplicationRecord
  belongs_to :coupon
  belongs_to :location

  validates :location_id, uniqueness: { scope: :coupon_id }
end
