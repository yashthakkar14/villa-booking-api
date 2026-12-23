require "rails_helper"

RSpec.describe Pricing::Stay do
  let(:villa) { build(:villa, weekday_price: 8_000, weekend_price: 10_000) }

  def kinds(check_in, check_out, special_prices = {})
    described_class.new(villa:, check_in: Date.parse(check_in), check_out: Date.parse(check_out), special_prices:)
                   .nights.map { |night| [ night.date.strftime("%a"), night.kind, night.price.to_i ] }
  end

  it "charges every night from check-in up to the night before check-out" do
    expect(kinds("2027-01-07", "2027-01-08").size).to eq 1
  end

  it "prices Friday and Saturday nights at the weekend price" do
    expect(kinds("2027-01-07", "2027-01-11")).to eq [
      [ "Thu", :weekday, 8_000 ], [ "Fri", :weekend, 10_000 ], [ "Sat", :weekend, 10_000 ], [ "Sun", :weekday, 8_000 ]
    ]
  end

  it "lets a special date price override the weekend price" do
    expect(kinds("2027-01-08", "2027-01-09", { Date.parse("2027-01-08") => BigDecimal("25000") }))
      .to eq [ [ "Fri", :special, 25_000 ] ]
  end

  it "handles a stay across the new year" do
    expect(kinds("2026-12-31", "2027-01-02").map(&:first)).to eq %w[Thu Fri]
  end

  it "rejects a check-out that is not after check-in" do
    expect { kinds("2027-01-07", "2027-01-07") }.to raise_error(ArgumentError)
  end
end
