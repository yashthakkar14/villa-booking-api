# An error the API answers with an HTTP status, a stable machine-readable code and a message.
class ApiError < StandardError
  attr_reader :status, :code, :details

  def initialize(status, code, message, details = nil)
    @status = status
    @code = code
    @details = details
    super(message)
  end
end
