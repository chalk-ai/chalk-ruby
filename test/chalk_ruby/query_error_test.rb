require 'minitest/autorun'
require 'chalk_ruby/grpc_client'
require 'chalk_ruby/http/response'

class QueryErrorTest < Minitest::Test
  def test_http_query_errors
    [
      [503, 'v1/query/online', 'NO HEALTHY UPSTREAM', ChalkRuby::ENGINE_STARTUP_HINT],
      [503, 'v1/query/online', 'proxy: upstream connect error', ChalkRuby::ENGINE_STARTUP_HINT],
      [503, 'v1/query/online', '{"description":"busy","message":"unrelated"}', 'busy'],
      [502, 'v1/query/online', 'no healthy upstream', 'no healthy upstream'],
      [503, 'v1/upload', 'no healthy upstream', 'no healthy upstream']
    ].each do |status, path, body, expected|
      response = ChalkRuby::Http::Response.new(status: status, error: body)
      requester = Object.new
      requester.define_singleton_method(:send_request) { |**| response }
      client = ChalkRuby::Http::HttpRequesterChalk.new(requester: requester)
      error = assert_raises(ChalkRuby::ChalkHttpError) do
        client.send_request(method: :post, host: 'test', path: path, headers: {}, body: nil, timeout: nil, connect_timeout: nil)
      end
      assert_equal status, error.code
      assert_equal expected, error.message
    end
  end

  def test_grpc_auth_failure_preserves_original_error
    original = GRPC::Unavailable.new('no healthy upstream')
    client = ChalkRuby::GrpcClient.allocate
    client.define_singleton_method(:red_arrow_available?) { true }
    client.define_singleton_method(:to_feather) { |_| '' }
    client.define_singleton_method(:query_service) do
      api_server_interceptor.request_response(request: nil, call: nil, method: nil, metadata: {}) { raise original }
    end

    [:query, :query_bulk].each do |method|
      error = assert_raises(GRPC::Unavailable) { client.public_send(method, input: {}, output: []) }
      assert_same original, error
    end
  end

  def test_grpc_unavailable_preserves_metadata
    service = Object.new
    def service.online_query(_request)
      raise GRPC::Unavailable.new('upstream connect error or disconnect', { 'trace' => '123' })
    end
    client = ChalkRuby::GrpcClient.allocate
    client.define_singleton_method(:query_service) { service }
    error = assert_raises(GRPC::Unavailable) { client.query(input: {}, output: []) }
    assert_equal ChalkRuby::ENGINE_STARTUP_HINT, error.details
    assert_equal '123', error.metadata['trace']
  end
end
