# frozen_string_literal: true

# Request-contract coverage for client.voice.webhooks.
# Run from sdks/ruby: ruby -Ilib test/voice_webhooks_test.rb
require "cgi"
require "json"
require "uri"
require "signalhouse_sms/errors"
require "signalhouse_sms/http_client"
require "signalhouse_sms/domains/voice"

# Capture serialized requests without sending them; mirrors HttpClient's query and validation rules.
class VoiceWebhooksSpyClient
  attr_reader :calls

  def initialize
    @calls = []
  end

  def get_query_string(params)
    SignalHouseSms::HttpClient.new(base_url: "https://example.invalid", api_key: "k").get_query_string(params)
  end

  def require_params(fields)
    fields.each { |name, value| raise SignalHouseSms::ValidationError.new(name.to_s) if value.nil? }
  end

  def request(path, **options)
    @calls << [path, options]
    { success: true }
  end
end

def check(condition, message)
  raise message unless condition
end

def raises?(error_class)
  yield
  false
rescue error_class
  true
end

id = "11111111-1111-4111-8111-111111111111"
base = "/voice/api/v1/webhooks"

voice = SignalHouseSms::Voice.new(VoiceWebhooksSpyClient.new, false)
check(voice.webhooks.is_a?(SignalHouseSms::VoiceWebhooks), "reachable as client.voice.webhooks")

# ---- Endpoints ----------------------------------------------------------------

client = VoiceWebhooksSpyClient.new
webhooks = SignalHouseSms::VoiceWebhooks.new(client, false)
endpoint = { name: "Call log", url: "https://hooks.example.com/voice", eventTypes: ["call.completed", "call.missed"] }

webhooks.create_endpoint(endpoint_data: endpoint)
webhooks.list_endpoints
webhooks.get_endpoint(id: id)
webhooks.update_endpoint(id: id, endpoint_data: { enabled: false })
webhooks.rotate_endpoint_secret(id: id)
webhooks.delete_endpoint(id: id, token: "t", idempotency_key: "k1")

create, list, get, update, rotate, delete = client.calls

check(create[0] == "#{base}/endpoints" && create[1][:method] == :post && create[1][:body] == endpoint, "create posts the endpoint")
check(list[0] == "#{base}/endpoints" && list[1][:method] == :get, "list path")
check(get[0] == "#{base}/endpoints/#{id}" && get[1][:method] == :get, "get")
check(update[0] == "#{base}/endpoints/#{id}" && update[1][:method] == :put && update[1][:body] == { enabled: false }, "update puts the changes")
check(rotate[0] == "#{base}/endpoints/#{id}/rotate-secret" && rotate[1][:method] == :post, "rotate-secret path")
check(JSON.generate(rotate[1][:body]) == "{}", "rotate-secret sends {}")
check(delete[0] == "#{base}/endpoints/#{id}" && delete[1][:method] == :delete, "delete")
check(delete[1][:token] == "t" && delete[1][:headers] == { "Idempotency-Key" => "k1" }, "per-call token and idempotency key pass through")

check(raises?(SignalHouseSms::ValidationError) { webhooks.create_endpoint(endpoint_data: nil) }, "create requires endpoint_data")
check(raises?(SignalHouseSms::ValidationError) { webhooks.get_endpoint(id: nil) }, "get requires an id")
check(raises?(SignalHouseSms::ValidationError) { webhooks.update_endpoint(id: id, endpoint_data: nil) }, "update requires endpoint_data")
check(raises?(SignalHouseSms::ValidationError) { webhooks.delete_endpoint(id: nil) }, "delete requires an id")
check(raises?(SignalHouseSms::ValidationError) { webhooks.rotate_endpoint_secret(id: nil) }, "rotate requires an id")
check(client.calls.length == 6, "a missing parameter sends nothing")

encoded = VoiceWebhooksSpyClient.new
SignalHouseSms::VoiceWebhooks.new(encoded, false).get_endpoint(id: "a/b")
check(encoded.calls[0][0] == "#{base}/endpoints/a%2Fb", "endpoint ids are URL-encoded")

# ---- Deliveries ---------------------------------------------------------------

client = VoiceWebhooksSpyClient.new
webhooks = SignalHouseSms::VoiceWebhooks.new(client, false)

webhooks.list_deliveries
webhooks.list_deliveries(endpoint_id: id, event_id: "evt-1", page: 2, limit: 50)
webhooks.list_deliveries(endpoint_id: "", event_id: "", limit: 5)

unfiltered, filtered, blank = client.calls

check(unfiltered[0] == "#{base}/deliveries" && unfiltered[1][:method] == :get, "list_deliveries without filters sends no query: #{unfiltered[0]}")
check(filtered[0] == "#{base}/deliveries?endpoint_id=#{id}&event_id=evt-1&page=2&limit=50" && filtered[1][:method] == :get,
      "list_deliveries sends snake_case filters: #{filtered[0]}")
check(blank[0] == "#{base}/deliveries?limit=5", "list_deliveries skips blank ids: #{blank[0]}")

puts "voice webhooks: ok"
