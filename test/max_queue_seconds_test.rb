# frozen_string_literal: true

# Request-contract coverage for max_queue_seconds on the send methods.
# Run from sdks/ruby: ruby -Ilib test/max_queue_seconds_test.rb
require "json"
require "signalhouse_sms/errors"
require "signalhouse_sms/http_client"
require "signalhouse_sms/domains/messages"
require "minitest/autorun"

# Capture request bodies without sending them.
class MaxQueueSpyClient
  attr_reader :sent

  def require_params(_fields); end

  def request(_path, **options)
    @sent = options[:body]
  end
end

class MaxQueueSecondsTest < Minitest::Test
  def test_on_the_wire_only_when_set
    client = MaxQueueSpyClient.new
    messages = SignalHouseSms::Messages.new(client, client, false)
    args = { sender_phone_number: "15550000001", recipient_phone_numbers: ["15550000002"], message_body: "hi" }
    { send_sms: [:maxQueueSeconds, 120], send_mms: ["maxQueueSeconds", "120"], send_group_message: ["maxQueueSeconds", "120"] }.each do |name, (key, expected)|
      messages.public_send(name, **args, max_queue_seconds: 120)
      assert_equal expected, client.sent[key]
      messages.public_send(name, **args)
      refute client.sent.key?(key)
    end
  end
end
