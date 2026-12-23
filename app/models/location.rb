class Location < ApplicationRecord
  has_many :villas, dependent: :restrict_with_error
  has_many :coupon_locations, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true, uniqueness: { case_sensitive: false }
end
