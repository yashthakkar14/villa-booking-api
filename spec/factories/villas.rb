FactoryBot.define do
  factory :villa do
    sequence(:name) { |n| "Villa #{n}" }
    location
    max_guests { 6 }
    weekday_price { 6000 }
    weekend_price { 9000 }
  end
end
