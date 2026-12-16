# frozen_string_literal: true

# Request-contract coverage for the expected subgroup on the agent pause and resume calls.
# Run from sdks/ruby: ruby -Ilib test/agent_pauses_test.rb
require "cgi"
require "signalhouse_sms/errors"
require "signalhouse_sms/http_client"
require "signalhouse_sms/domains/agents"

# Capture serialized requests without sending them; inherits the real query serialization.
class AgentPausesSpyClient < SignalHouseSms::HttpClient
  attr_reader :calls

  def initialize
    super(base_url: "https://example.invalid", api_key: "k")
    @calls = []
  end

  def request(path, **options)
    @calls << [options[:method], path, options[:body]]
    { success: true }
  end
end

def check(condition, message)
  raise message unless condition
end

client = AgentPausesSpyClient.new
agents = SignalHouseSms::Agents.new(client, false)
conversation = { channel: "sms", endpoint_value: "14195550100", contact_identifier: "19185550111" }
path = "/agent/pauses/sms/14195550100/19185550111"

agents.resume_agent_conversation(**conversation, expected_subgroup_id: "S0000001")
check(client.calls.last == [:delete, "#{path}?expectedSubgroupId=S0000001", nil], "resume sends it in the query: #{client.calls.last}")

agents.resume_agent_conversation(**conversation)
check(client.calls.last == [:delete, path, nil], "resume without it is unchanged: #{client.calls.last}")

agents.resume_agent_conversation(**conversation, expected_subgroup_id: "")
check(client.calls.last == [:delete, "#{path}?expectedSubgroupId=", nil], "resume sends an empty one, so the API refuses it: #{client.calls.last}")

sent = client.calls.length
[[], ["S0000001"], 1].each do |value|
  refused = begin
    agents.resume_agent_conversation(**conversation, expected_subgroup_id: value)
    false
  rescue SignalHouseSms::ValidationError => e
    e.status == 400
  end
  check(refused && client.calls.length == sent, "resume refuses a non-string: #{value.inspect}")
end

pause_data = { reason: "human_reply", expectedSubgroupId: "S0000001" }
agents.pause_agent_conversation(**conversation, pause_data: pause_data)
check(client.calls.last == [:put, path, pause_data], "pause sends it in the body: #{client.calls.last}")

agents.pause_agent_conversation(**conversation)
check(client.calls.last == [:put, path, {}], "pause without it is unchanged: #{client.calls.last}")

puts "Agent pauses Ruby contracts passed (pause_agent_conversation, resume_agent_conversation expected subgroup)"
