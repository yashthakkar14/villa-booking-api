require "rails_helper"

RSpec.describe Pricing::Gst do
  it "charges 5% up to and including ₹7,500 a night and 18% above" do
    expect(described_class.rate_for(BigDecimal("7500"))).to eq BigDecimal("0.05")
    expect(described_class.rate_for(BigDecimal("7500.01"))).to eq BigDecimal("0.18")
    expect(described_class.rate_for(BigDecimal("0"))).to eq BigDecimal("0.05")
  end
end
