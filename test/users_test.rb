# frozen_string_literal: true

# Request-contract coverage for the users domain list filters and filter options.
# Run from sdks/ruby: ruby -Ilib test/users_test.rb
require "cgi"
require "uri"
require "signalhouse_sms/errors"
require "signalhouse_sms/http_client"
require "signalhouse_sms/domains/users"

# Placeholder credential for the query-string helper.
TEST_KEY = "k"

# Capture serialized requests without sending them; serializes queries with HttpClient itself.
class UsersSpyClient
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

client = UsersSpyClient.new
users = SignalHouseSms::Users.new(client, true)
expected = "?groupIds=G1&groupIds=G2&subgroupIds=S1&status=active&status=inactive"
filters = { group_ids: %w[G1 G2], subgroup_ids: ["S1"], status: %w[active inactive] }

users.admin.get_users(**filters)
path, options = client.calls.last
check(path == "/user#{expected}" && options[:method] == :get, "admin get_users: #{path}")

users.get_users(**filters)
check(client.calls.last[0] == "/user#{expected}", "get_users: #{client.calls.last[0]}")

users.get_users(status: "active")
check(client.calls.last[0] == "/user?status=active", "a String is one key")

users.admin.get_users(email: "a@b.co")
check(client.calls.last[0] == "/user?email=a%40b.co", "admin get_users without filters is unchanged")

users.admin.get_user_filter_options(search: "acme", limit: 50)
path, options = client.calls.last
check(path == "/user/filter-options?search=acme&limit=50" && options[:method] == :get, "filter options: #{path}")

users.admin.get_user_filter_options
check(client.calls.last[0] == "/user/filter-options", "filter options without params")

puts "Users Ruby contracts passed (get_users filters, get_user_filter_options)"
