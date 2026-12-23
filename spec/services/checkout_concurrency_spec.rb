require "rails_helper"

# Real parallel checkouts: each thread has its own database connection and its own transaction,
# so transactional tests are switched off here and the data is removed afterwards.
RSpec.describe Checkout, "under concurrency" do
  self.use_transactional_tests = false

  THREADS = 4 # the main thread keeps one of the pool's 5 connections

  let!(:villa) { create(:villa) }
  let(:search) do
    StaySearch.new({ check_in: "2027-01-04", check_out: "2027-01-07", guests: "2" }, today: Date.new(2026, 12, 20))
  end

  after { [ Booking, CouponVilla, CouponLocation, Coupon, DatePrice, Villa, Location ].each(&:delete_all) }

  # Starts every checkout at the same moment and returns :booked or the error code for each.
  def race(searches)
    start = Concurrent::CountDownLatch.new(1)
    threads = searches.each_with_index.map do |stay, index|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          start.wait
          Checkout.call(user_id: index + 1, villa:, search: stay)
          :booked
        rescue ApiError => error
          error.code
        end
      end
    end
    start.count_down
    threads.map(&:value)
  end

  it "books exactly one of many simultaneous checkouts for the same nights" do
    results = race(Array.new(THREADS) { search })

    expect(results.count(:booked)).to eq 1
    expect(results.count("villa_unavailable")).to eq THREADS - 1
    expect(Booking.count).to eq 1
  end

  it "is still safe when the Rails overlap check is skipped: the database constraint decides" do
    allow_any_instance_of(Booking).to receive(:villa_free_for_stay)
    allow_any_instance_of(Checkout).to receive(:already_booked?).and_return(false)

    results = race(Array.new(THREADS) { search })

    expect(results.count(:booked)).to eq 1
    expect(results.count("villa_unavailable")).to eq THREADS - 1
  end

  it "books all simultaneous checkouts whose stays don't overlap" do
    stays = (0...THREADS).map do |week|
      check_in = Date.new(2027, 1, 4) + (week * 7)
      StaySearch.new({ check_in: check_in.iso8601, check_out: (check_in + 3).iso8601, guests: "2" }, today: Date.new(2026, 12, 20))
    end

    expect(race(stays)).to all(eq :booked)
    expect(Booking.count).to eq THREADS
  end
end
