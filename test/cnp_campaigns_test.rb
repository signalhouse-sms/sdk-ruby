# frozen_string_literal: true

# Checks the method, path and query the customer CNP campaign list sends, and that a missing group fails before
# anything is sent. Run from sdks/ruby: ruby -Ilib test/cnp_campaigns_test.rb
require "signalhouse_sms/errors"
require "signalhouse_sms/http_client"
require "signalhouse_sms/domains/campaigns"

# HttpClient needs an API key to be built; this one is never sent.
TEST_KEY = "k"

# Records each request instead of sending it. Query strings come from the real HttpClient, so the test sees what
# the SDK actually sends.
class CnpCampaignsSpyClient
  attr_reader :calls

  def initialize
    @calls = []
  end

  def get_query_string(params)
    SignalHouseSms::HttpClient.new(base_url: "https://example.invalid", api_key: TEST_KEY).get_query_string(params)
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

client = CnpCampaignsSpyClient.new
campaigns = SignalHouseSms::Campaigns.new(client, client, false)

campaigns.get_group_cnp_campaigns(group_id: "G0000001", page: 2, limit: 50)
path, options = client.calls.last
check(path == "/campaign/cnp/group/G0000001?page=2&limit=50" && options[:method] == :get, "get_group_cnp_campaigns: #{path}")
check(options[:body].nil?, "get_group_cnp_campaigns is a GET without a body")

campaigns.get_group_cnp_campaigns(group_id: "G/1")
check(client.calls.last[0] == "/campaign/cnp/group/G%2F1", "get_group_cnp_campaigns without paging")

sent = client.calls.length
begin
  campaigns.get_group_cnp_campaigns(group_id: nil)
  raise "groupId: no ValidationError"
rescue SignalHouseSms::ValidationError => e
  check(e.message == "Missing required parameter: groupId", "groupId: #{e.message}")
end
check(client.calls.length == sent, "a missing group sends nothing")

puts "CNP campaigns Ruby contracts passed"
