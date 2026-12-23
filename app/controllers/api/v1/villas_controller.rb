module Api
  module V1
    class VillasController < ApplicationController
      SORTS = { "price_asc" => 1, "price_desc" => -1 }.freeze
      DEFAULT_PER_PAGE = 20
      MAX_PER_PAGE = 50

      # GET /api/v1/villas?check_in=&check_out=&guests=&coupon_code=&sort=&page=&per_page=
      def index
        search = StaySearch.new(params).tap(&:validate!)
        direction, page, per_page = listing_options

        villas = Villa.available_for(search.check_in, search.check_out, search.guests).includes(:location).to_a
        # Final price is computed, not stored, so sorting and paging happen after pricing.
        sorted = VillaQuotes.for(villas, search).sort_by { |villa, result| [ direction * result.quote.total, villa.id ] }
        page_items = sorted.drop((page - 1) * per_page).first(per_page)

        render json: {
          data: page_items.map { |villa, result| VillaQuoteSerializer.call(villa, result) },
          meta: { page:, per_page:, total_count: sorted.size, total_pages: (sorted.size.to_f / per_page).ceil }
        }
      end

      # GET /api/v1/villas/:id?check_in=&check_out=&guests=&coupon_code=
      def show
        villa = Villa.includes(:location).find(params[:id])
        search = StaySearch.new(params).tap(&:validate!)
        result = VillaQuotes.for([ villa ], search).fetch(villa)

        render json: { data: VillaQuoteSerializer.call(villa, result, with_nights: true).merge(availability(villa, search)) }
      end

      private

      def listing_options
        errors = {}
        direction = SORTS.fetch(params.fetch(:sort, "price_asc")) { errors[:sort] = [ "must be one of: #{SORTS.keys.join(', ')}" ] }
        page = positive_integer(:page, 1, errors)
        per_page = positive_integer(:per_page, DEFAULT_PER_PAGE, errors)
        errors[:per_page] = [ "can be at most #{MAX_PER_PAGE}" ] if per_page && per_page > MAX_PER_PAGE
        raise InvalidParams, errors if errors.any?

        [ direction, page, per_page ]
      end

      def positive_integer(name, default, errors)
        value = params.fetch(name, default.to_s).to_s
        return value.to_i if value.match?(/\A[1-9]\d{0,8}\z/) # up to 9 digits, so paging maths stays small

        errors[name] = [ "must be a whole number greater than 0" ]
        nil
      end

      # The price is shown even when the villa can't be booked, with the reason.
      def availability(villa, search)
        reason =
          if search.guests > villa.max_guests
            "Villa fits at most #{villa.max_guests} guests"
          elsif villa.bookings.overlapping(search.check_in, search.check_out).exists?
            "Villa is already booked for these dates"
          end
        { available: reason.nil?, unavailable_reason: reason }
      end
    end
  end
end
