require "rails_helper"

RSpec.describe "Errors Rails answers before a controller runs" do
  # Production hides error details (consider_all_requests_local is false); the test env shows them by default.
  around do |example|
    config = Rails.application.env_config
    config["action_dispatch.show_detailed_exceptions"] = false
    example.run
  ensure
    config.delete("action_dispatch.show_detailed_exceptions")
  end

  def json = response.parsed_body

  it "answers an unknown route with a JSON 404" do
    get "/api/v1/nope"
    expect(response).to have_http_status(:not_found)
    expect(response.media_type).to eq "application/json"
    expect(json["error"]).to eq("code" => "not_found", "message" => "Not Found")
  end

  it "answers a malformed query string with a JSON 400" do
    get "/api/v1/villas?check_in=2027-01-04&check_in[]=a"
    expect(response).to have_http_status(:bad_request)
    expect(json["error"]).to eq("code" => "bad_request", "message" => "Bad Request")
  end
end
