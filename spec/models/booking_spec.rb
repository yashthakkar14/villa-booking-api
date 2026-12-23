require "rails_helper"

RSpec.describe Booking do
  let(:villa) { create(:villa, max_guests: 4) }

  describe ".overlapping" do
    before { create(:booking, villa:, check_in: Date.new(2026, 12, 30), check_out: Date.new(2027, 1, 2)) }

    def clashes?(check_in, check_out)
      Booking.overlapping(Date.parse(check_in), Date.parse(check_out)).exists?
    end

    it "ignores stays entirely before or after" do
      expect(clashes?("2026-12-26", "2026-12-29")).to be false
      expect(clashes?("2027-01-05", "2027-01-08")).to be false
    end

    it "allows back-to-back stays on both sides" do
      expect(clashes?("2026-12-27", "2026-12-30")).to be false
      expect(clashes?("2027-01-02", "2027-01-04")).to be false
    end

    it "catches stays sticking out on either side, inside, or covering the booking" do
      expect(clashes?("2026-12-28", "2026-12-31")).to be true
      expect(clashes?("2027-01-01", "2027-01-04")).to be true
      expect(clashes?("2026-12-31", "2027-01-01")).to be true
      expect(clashes?("2026-12-29", "2027-01-05")).to be true
    end
  end

  describe "validations" do
    it "rejects a check-out on or before check-in" do
      booking = build(:booking, villa:, check_in: Date.new(2027, 1, 10), check_out: Date.new(2027, 1, 10))
      expect(booking).not_to be_valid
      expect(booking.errors[:check_out]).to include("must be after check-in")
    end

    it "rejects more guests than the villa allows" do
      expect(build(:booking, villa:, guests: 5)).not_to be_valid
      expect(build(:booking, villa:, guests: 4)).to be_valid
    end

    it "rejects a stay that overlaps another booking of the same villa" do
      create(:booking, villa:)
      clash = build(:booking, villa:, check_in: Date.new(2027, 1, 12), check_out: Date.new(2027, 1, 18))

      expect(clash).not_to be_valid
      expect(clash.errors[:base]).to include("Villa is already booked for these dates")
    end

    it "allows the same dates at a different villa" do
      create(:booking, villa:)
      expect(build(:booking, villa: create(:villa))).to be_valid
    end

    it "lets an existing booking be saved again without clashing with itself" do
      booking = create(:booking, villa:)
      expect(booking.update(guests: 3)).to be true
    end
  end

  describe "database guarantees" do
    it "refuses an overlapping booking even when validations are skipped" do
      create(:booking, villa:)
      clash = build(:booking, villa:, check_in: Date.new(2027, 1, 12), check_out: Date.new(2027, 1, 18))

      expect { clash.save!(validate: false) }.to raise_error(ActiveRecord::ExclusionViolation)
    end

    it "allows a back-to-back booking at the database level too" do
      create(:booking, villa:)
      next_stay = build(:booking, villa:, check_in: Date.new(2027, 1, 15), check_out: Date.new(2027, 1, 17))

      expect { next_stay.save!(validate: false) }.not_to raise_error
    end

    it "refuses a total that does not add up" do
      booking = build(:booking, villa:, subtotal: 30_000, discount: 1_000, gst: 1_450, total: 31_500)
      expect { booking.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid, /bookings_total_adds_up/)
    end
  end

  it "counts nights excluding the check-out day" do
    expect(build(:booking, check_in: Date.new(2026, 12, 30), check_out: Date.new(2027, 1, 2)).nights).to eq 3
  end
end
