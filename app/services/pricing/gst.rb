module Pricing
  # GST rate for one night, decided on that night's price after discount.
  module Gst
    LOW_RATE_LIMIT = BigDecimal("7500")

    def self.rate_for(night_price)
      night_price <= LOW_RATE_LIMIT ? BigDecimal("0.05") : BigDecimal("0.18")
    end
  end
end
