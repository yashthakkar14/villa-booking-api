FactoryBot.define do
  factory :coupon do
    sequence(:code) { |n| "CODE#{n}" }
    discount_type { "percent" }
    value { 10 }
  end
end
