require "rails_helper"

RSpec.describe DatePrice do
  let(:existing) { create(:date_price) }

  it "rejects a second price for the same villa and date" do
    duplicate = build(:date_price, villa: existing.villa, date: existing.date)

    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:date]).to include("has already been taken")
  end

  it "is blocked by the database even when validations are skipped" do
    duplicate = build(:date_price, villa: existing.villa, date: existing.date)
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "allows the same date for another villa" do
    expect(build(:date_price, date: existing.date)).to be_valid
  end
end
