# Prices many villas for one search with a fixed number of queries, however many villas there are.
class VillaQuotes
  def self.for(villas, search)
    new(villas, search).to_h
  end

  def initialize(villas, search)
    @villas = villas
    @search = search
  end

  # { villa => Pricing::Engine::Result }
  def to_h
    special_prices = load_special_prices
    coupons = load_coupons

    @villas.index_with do |villa|
      stay = Pricing::Stay.new(villa:, check_in: @search.check_in, check_out: @search.check_out,
                               special_prices: special_prices.fetch(villa.id, {}))
      Pricing::Engine.call(stay:, coupons:, code: @search.coupon_code, today: @search.today)
    end
  end

  private

  def load_special_prices
    DatePrice.where(villa_id: @villas.map(&:id), date: @search.check_in...@search.check_out)
             .group_by(&:villa_id)
             .transform_values { |prices| prices.to_h { |date_price| [ date_price.date, date_price.price ] } }
  end

  # Active auto-apply coupons, plus the typed one even if inactive, so its error can be explained.
  def load_coupons
    scope = Coupon.where(active: true, auto_apply: true)
    code = Coupon.normalize_value_for(:code, @search.coupon_code) if @search.coupon_code
    # Postgres text can't hold a NUL byte, so no coupon has one: skip the query and let the code be "not found".
    scope = scope.or(Coupon.where(code:)) if code && !code.include?("\0")
    scope.includes(:coupon_villas, :coupon_locations).to_a
  end
end
