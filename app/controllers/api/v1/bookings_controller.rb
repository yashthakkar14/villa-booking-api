module Api
  module V1
    class BookingsController < ApplicationController
      ID_FORMAT = /\A[1-9]\d{0,17}\z/ # up to 18 digits, so it always fits a bigint column
      MONEY_FORMAT = /\A\d+(\.\d{1,2})?\z/

      rate_limit to: 10, within: 1.minute, by: -> { request.headers["HTTP_USER_ID"].presence || request.remote_ip },
                 with: -> {
                   response.set_header("Retry-After", "60")
                   render_error(:too_many_requests, "rate_limited", "Too many booking attempts, please wait a minute")
                 }

      # POST /api/v1/bookings  (header user_id; JSON body: villa_id, check_in, check_out, guests, coupon_code, expected_total)
      def create
        user_id = current_user_id
        search = StaySearch.new(params)
        check_input!(search)
        villa = Villa.find(params[:villa_id])
        booking = Checkout.call(user_id:, villa:, search:, expected_total:)

        render status: :created, json: { data: BookingSerializer.call(booking) }
      end

      private

      # There is no login in this brief; the caller identifies the user with a user_id header.
      def current_user_id
        value = request.headers["HTTP_USER_ID"].to_s
        return value.to_i if value.match?(ID_FORMAT)

        raise ApiError.new(:bad_request, "missing_user", "Send the user_id header as a whole number greater than 0")
      end

      # Reports every problem with the input in one answer, before anything is looked up.
      def check_input!(search)
        errors = search.invalid? ? search.errors.to_hash : {}
        errors[:villa_id] = [ "must be a whole number greater than 0" ] unless params[:villa_id].to_s.match?(ID_FORMAT)
        if params[:expected_total].present? && !params[:expected_total].to_s.match?(MONEY_FORMAT)
          errors[:expected_total] = [ "must be an amount like 46020.00" ]
        end
        raise InvalidParams, errors if errors.any?
      end

      # Optional: the final price the client showed the user, so a changed price is refused instead of charged.
      def expected_total
        BigDecimal(params[:expected_total].to_s) if params[:expected_total].present?
      end
    end
  end
end
