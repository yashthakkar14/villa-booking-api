class ApplicationController < ActionController::API
  rescue_from ApiError do |error|
    render_error(error.status, error.code, error.message, error.details)
  end

  rescue_from ActionDispatch::Http::Parameters::ParseError do
    render_error(:bad_request, "invalid_json", "The request body is not valid JSON")
  end

  rescue_from ActiveRecord::RecordNotFound do |error|
    render_error(:not_found, "not_found", "#{error.model || 'Record'} not found")
  end

  # Temporary database trouble (a timeout, a broken deadlock, the database restarting): the client should retry.
  rescue_from ActiveRecord::LockWaitTimeout, ActiveRecord::QueryCanceled, ActiveRecord::Deadlocked,
              ActiveRecord::ConnectionNotEstablished, ActiveRecord::ConnectionFailed do
    response.set_header("Retry-After", "1")
    render_error(:service_unavailable, "busy", "The server is busy, please retry")
  end

  private

  def render_error(status, code, message, details = nil)
    render status:, json: { error: { code:, message:, details: }.compact }
  end
end
