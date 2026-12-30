# frozen_string_literal: true

# Request-contract coverage for the insights namespace.
# Run from sdks/ruby: ruby -Ilib test/insights_test.rb
require "cgi"
require "uri"
require "signalhouse_sms/errors"
require "signalhouse_sms/http_client"
require "signalhouse_sms/domains/insights"

# Capture serialized requests without sending them; serializes queries with HttpClient itself.
class InsightsSpyClient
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
rescue error_class => e
  e
end

def pairs_of(path)
  URI.decode_www_form(URI.parse(path).query || "")
end

client = InsightsSpyClient.new
insights = SignalHouseSms::Insights.new(client, false)

insights.get_insight_report(group_id: "G0000001", level: "campaign", id: "CABC123", window_days: 30, token: "session")
path, options = client.calls.last
check(path == "/insights?groupId=G0000001&level=campaign&id=CABC123&windowDays=30", "get_insight_report path")
check(options[:method] == :get && options[:token] == "session", "get_insight_report options")
insights.get_insight_report(group_id: "G0000001", level: "account")
check(client.calls.last[0] == "/insights?groupId=G0000001&level=account", "get_insight_report leaves out what is not given")
insights.get_insight_report(group_id: "G0000001", level: "account", window_days: 7, start_date: "2026-12-01",
                            end_date: "2026-12-07", date_bounds: "day")
check(client.calls.last[0] == "/insights?groupId=G0000001&level=account&windowDays=7&startDate=2026-12-01&endDate=2026-12-07&dateBounds=day",
      "get_insight_report sends the dates and date_bounds")
count = client.calls.length
check(raises?(SignalHouseSms::ValidationError) { insights.get_insight_report(group_id: "G0000001", level: nil) }, "get_insight_report requires level")
check(client.calls.length == count, "get_insight_report sends nothing without level")

insights.get_reply_insights(group_id: "G0000001", start_date: "2026-12-01", end_date: "2026-12-07", date_bounds: "exact",
                            subgroup_id: "S0000001", brand_id: "BABC123", campaign_id: %w[CABC123 CDEF456],
                            phone_number: "+15555550100", carrier: ["AT&T Wireless", "Carrier, Inc."],
                            channel: %w[tenDLC tollFree], region: "US", token: "session")
path, options = client.calls.last
check(URI.parse(path).path == "/insights/replies" && options[:method] == :get && options[:token] == "session", "get_reply_insights")
check(pairs_of(path) == [
  %w[groupId G0000001], %w[startDate 2026-12-01], %w[endDate 2026-12-07], %w[dateBounds exact],
  %w[subgroupId S0000001], %w[brandId BABC123], ["campaignId", "CABC123,CDEF456"], ["phoneNumber", "+15555550100"],
  ["carrier", "AT&T Wireless"], ["carrier", "Carrier, Inc."], ["channel", "tenDLC,tollFree"], %w[region US]
], "get_reply_insights joins filter lists and repeats carrier")

insights.get_message_insight(group_id: "G0000001", id: "6750f1c2a1b2c3d4e5f60718")
path, options = client.calls.last
check(path == "/insights/message?groupId=G0000001&id=6750f1c2a1b2c3d4e5f60718" && options[:method] == :get, "get_message_insight")
count = client.calls.length
check(raises?(SignalHouseSms::ValidationError) { insights.get_message_insight(group_id: "G0000001", id: nil) }, "get_message_insight requires id")
check(client.calls.length == count, "get_message_insight sends nothing without id")

insights.get_voice_insights(group_id: "G0000001", start_date: "2026-12-08", end_date: "2026-12-14",
                            previous_start_date: "2026-12-01", previous_end_date: "2026-12-07", direction: "OUTBOUND",
                            call_source: "AI_VOICE,WEBRTC", subgroup_id: "S0000001", number: "+15555550100",
                            carrier: "AT&T Wireless", token: "session")
path, options = client.calls.last
check(URI.parse(path).path == "/insights/voice" && options[:method] == :get && options[:token] == "session", "get_voice_insights")
check(pairs_of(path) == [
  %w[groupId G0000001], %w[startDate 2026-12-08], %w[endDate 2026-12-14], %w[previousStartDate 2026-12-01],
  %w[previousEndDate 2026-12-07], %w[direction OUTBOUND], ["callSource", "AI_VOICE,WEBRTC"], %w[subgroupId S0000001],
  ["number", "+15555550100"], ["carrier", "AT&T Wireless"]
], "get_voice_insights sends its periods and filters")

puts "Insights Ruby contracts passed (get_insight_report, get_reply_insights, get_message_insight, get_voice_insights, validation)"
