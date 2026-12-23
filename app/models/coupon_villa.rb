class CouponVilla < ApplicationRecord
  belongs_to :coupon
  belongs_to :villa

  validates :villa_id, uniqueness: { scope: :coupon_id }
end
