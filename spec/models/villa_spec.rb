require "rails_helper"

RSpec.describe Villa do
  it "requires positive guest capacity and prices" do
    villa = build(:villa, max_guests: 0, weekday_price: 0, weekend_price: -1)

    expect(villa).not_to be_valid
    expect(villa.errors.attribute_names).to include(:max_guests, :weekday_price, :weekend_price)
  end

  it "cannot be deleted while it has bookings" do
    villa = create(:booking).villa

    expect(villa.destroy).to be false
    expect(villa.errors[:base]).to be_present
  end

  it "cannot be deleted while a coupon targets it, so the coupon never silently widens" do
    villa = create(:villa)
    create(:coupon, villas: [ villa ])

    expect(villa.destroy).to be false
    expect { villa.delete }.to raise_error(ActiveRecord::InvalidForeignKey)
  end
end
