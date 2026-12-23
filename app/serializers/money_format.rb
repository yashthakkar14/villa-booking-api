# Money in JSON: a string with 2 decimals, formatted from BigDecimal so no float rounding creeps in.
module MoneyFormat
  def self.call(amount)
    ActiveSupport::NumberHelper.number_to_rounded(amount, precision: 2)
  end
end
