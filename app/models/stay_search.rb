# The stay a user asks about: dates, guests and an optional coupon code, validated.
class StaySearch
  include ActiveModel::Validations

  MAX_NIGHTS = 30

  attr_reader :check_in, :check_out, :guests, :coupon_code, :today

  validates :check_in, :check_out, presence: { message: "must be a date in YYYY-MM-DD format" }
  validates :guests, presence: { message: "must be a whole number greater than 0" }
  validate :dates_in_order

  def initialize(params, today: Date.current)
    @check_in = parse_date(params[:check_in])
    @check_out = parse_date(params[:check_out])
    @guests = parse_positive_integer(params[:guests])
    @coupon_code = params[:coupon_code].presence
    @today = today
  end

  def validate!
    raise InvalidParams, errors.to_hash unless valid?
  end

  def nights
    (check_out - check_in).to_i
  end

  private

  def dates_in_order
    return unless check_in && check_out

    errors.add(:check_in, "can't be in the past") if check_in < today
    errors.add(:check_out, "must be after check-in") if check_out <= check_in
    errors.add(:check_out, "can be at most #{MAX_NIGHTS} nights after check-in") if nights > MAX_NIGHTS
  end

  # Exactly YYYY-MM-DD; other ISO 8601 forms (timestamps, week dates) are refused.
  def parse_date(value)
    Date.iso8601(value) if value.to_s.match?(/\A\d{4}-\d{2}-\d{2}\z/)
  rescue Date::Error
    nil
  end

  def parse_positive_integer(value)
    value.to_s.match?(/\A[1-9]\d*\z/) ? value.to_i : nil
  end
end
