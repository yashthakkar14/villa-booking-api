FactoryBot.define do
  factory :booking do
    villa
    user_id { 1 }
    check_in { Date.new(2027, 1, 10) }
    check_out { Date.new(2027, 1, 15) }
    guests { 2 }
    subtotal { 30_000 }
    discount { 0 }
    gst { 1_500 }
    total { 31_500 }
  end
end
