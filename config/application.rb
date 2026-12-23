require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"

Bundler.require(*Rails.groups)

module VillaBookingApi
  class Application < Rails::Application
    config.load_defaults 8.1

    config.autoload_lib(ignore: %w[assets tasks])

    # Dates such as "today" for coupon booking windows use Indian time.
    config.time_zone = "Asia/Kolkata"

    config.api_only = true

    # Errors Rails answers before a controller runs (unknown route, malformed URL) use the API's JSON error shape.
    config.exceptions_app = lambda do |env|
      status = env["PATH_INFO"].delete_prefix("/").to_i
      message = Rack::Utils::HTTP_STATUS_CODES.fetch(status, "Error")
      body = { error: { code: message.downcase.tr(" ", "_"), message: } }.to_json
      [ status, { "content-type" => "application/json; charset=utf-8" }, [ body ] ]
    end

    config.generators do |g|
      g.test_framework :rspec
      g.factory_bot dir: "spec/factories"
    end
  end
end
