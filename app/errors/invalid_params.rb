# Request parameters break a rule; details maps each parameter to its messages.
class InvalidParams < ApiError
  def initialize(details)
    super(:unprocessable_content, "invalid_params", "Some parameters are invalid", details)
  end
end
