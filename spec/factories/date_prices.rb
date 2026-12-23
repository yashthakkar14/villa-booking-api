FactoryBot.define do
  factory :date_price do
    villa
    date { Date.new(2027, 12, 31) }
    price { 25_000 }
  end
end
