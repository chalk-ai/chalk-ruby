require 'minitest/autorun'
require 'chalk_ruby/grpc_client'
require 'chalk_ruby/http/response'

class QueryErrorTest < Minitest::Test
  def test_http_query_errors
    [[503, 'v1/query/online', true], [502, 'v1/query/online', false], [503, 'v1/upload', false]].each do |status, path, hint|
      response = ChalkRuby::Http::Response.new(status: status, error: 'NO HEALTHY UPSTREAM')
      requester = Object.new
      requester.define_singleton_method(:send_request) { |**| response }
      client = ChalkRuby::Http::HttpRequesterChalk.new(requester: requester)
      error = assert_raises(ChalkRuby::ChalkHttpError) do
        client.send_request(method: :post, host: 'test', path: path, headers: {}, body: nil, timeout: nil, connect_timeout: nil)
      end
      assert_equal status, error.code
      assert_equal hint, error.message.include?('may be scaling back up')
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
    assert_includes error.details, 'may be scaling back up'
    assert_equal '123', error.metadata['trace']
  end
end
