module Pricing
  # The nights of a stay and each night's price before discount.
  class Stay
    Night = Data.define(:date, :price, :kind)
    WEEKEND_NIGHTS = [ 5, 6 ].freeze # Friday and Saturday

    attr_reader :villa, :nights

    # special_prices: { date => price } for this villa.
    def initialize(villa:, check_in:, check_out:, special_prices: {})
      raise ArgumentError, "check-out must be after check-in" unless check_out > check_in

      @villa = villa
      @nights = (check_in...check_out).map { |date| night_on(date, special_prices) }
    end

    private

    def night_on(date, special_prices)
      if special_prices.key?(date)
        Night.new(date, special_prices[date], :special)
      elsif WEEKEND_NIGHTS.include?(date.wday)
        Night.new(date, villa.weekend_price, :weekend)
      else
        Night.new(date, villa.weekday_price, :weekday)
      end
    end
  end
end
