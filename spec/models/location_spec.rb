require "rails_helper"

RSpec.describe Location do
  it "stores names with extra spaces removed" do
    expect(create(:location, name: "  North   Goa ").name).to eq "North Goa"
  end

  it "rejects a name that differs only in case" do
    create(:location, name: "Goa")
    expect(build(:location, name: "goa")).not_to be_valid
  end

  it "is blocked by the database even when validations are skipped" do
    create(:location, name: "Goa")
    expect { build(:location, name: "GOA").save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "cannot be deleted while villas use it" do
    location = create(:villa).location

    expect(location.destroy).to be false
    expect(location.errors[:base]).to be_present
  end

  it "cannot be deleted while a coupon targets it" do
    location = create(:location)
    create(:coupon, locations: [ location ])

    expect(location.destroy).to be false
    expect { location.delete }.to raise_error(ActiveRecord::InvalidForeignKey)
  end
end
