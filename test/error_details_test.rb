# frozen_string_literal: true

# A non-2xx response keeps the API's details, so callers can read codes such as SESSION_REVOKED.
# Run from sdks/ruby: ruby -Ilib test/error_details_test.rb
require "json"
require "signalhouse_sms/errors"
require "signalhouse_sms/http_client"

FakeResponse = Struct.new(:code, :body)

def check(condition, message)
  raise message unless condition
end

client = SignalHouseSms::HttpClient.new(base_url: "https://example.test", api_key: "k")
body = { error: "Your session has ended. Please sign in again.", details: { code: "SESSION_REVOKED" } }.to_json
result = client.send(:parse_response, FakeResponse.new("403", body))
check(result["success"] == false && result["status"] == 403, "a 403 is an error result")
check(result["details"] == { "code" => "SESSION_REVOKED" }, "details pass through")
check(!client.send(:parse_response, FakeResponse.new("500", "oops")).key?("details"), "no details when the body has none")

cap_body = { error: "Connector cap exceeded", details: { code: "CONNECTOR_CAP_EXCEEDED", cap: "hourly", limit: 100, retryAfterSeconds: 1800 } }.to_json
result = client.send(:parse_response, FakeResponse.new("429", cap_body))
check(result["status"] == 429 && result["error"] == "Connector cap exceeded", "a 429 keeps its error string")
check(result["details"]["code"] == "CONNECTOR_CAP_EXCEEDED", "429 details.code")
check(result["details"]["retryAfterSeconds"] == 1800, "429 details.retryAfterSeconds")

unavailable = { error: "Cap check unavailable", details: { code: "CONNECTOR_CAP_UNAVAILABLE", retryAfterSeconds: 30 } }.to_json
result = client.send(:parse_response, FakeResponse.new("503", unavailable))
check(result["status"] == 503 && result["details"]["code"] == "CONNECTOR_CAP_UNAVAILABLE", "503 details.code")
check(result["details"]["retryAfterSeconds"] == 30, "503 details.retryAfterSeconds")

check(!client.send(:parse_response, FakeResponse.new("400", { error: "Bad thing" }.to_json)).key?("details"), "no details key for a body without details")

puts "Error details Ruby contract passed"
