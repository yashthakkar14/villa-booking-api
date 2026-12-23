class DatePrice < ApplicationRecord
  belongs_to :villa

  validates :date, presence: true, uniqueness: { scope: :villa_id }
  validates :price, numericality: { greater_than: 0 }
end
