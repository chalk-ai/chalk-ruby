module ChalkRuby
  ENGINE_STARTUP_HINT = 'The query engine is temporarily unavailable. It may be scaling back up after a period of inactivity. Retry your query in a few seconds.'.freeze

  def self.query_gateway_error?(message)
    prefix = message.to_s.byteslice(0, 512).b.downcase
    !prefix.include?(ENGINE_STARTUP_HINT.downcase) &&
      (prefix.include?('no healthy upstream') || prefix.include?('upstream connect error'))
  end

  # Base exception class for errors thrown by the ChalkRuby
  # client library. ChalkError will be raised by any
  # network operation if ChalkRuby.init() has not been called.
  #
  class ChalkError < StandardError
  end

  # An exception class raised when the REST API returns an error.
  # The error code and message will be parsed out of the HTTP response,
  # which is also included in the response attribute.
  #
  class ChalkHttpError < ChalkError
    attr_accessor :code, :message

    def initialize(code:, message:)
      self.code    = code
      self.message = message
      super("#{self.code}: #{self.message}")
    end
  end
end
