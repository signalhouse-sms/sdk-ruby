# frozen_string_literal: true

require "cgi"

module SignalHouseSms
  # Voice Webhooks — the endpoints the Voice service sends call, recording and
  # conference events to. Events cover every call on the account, however the
  # number is routed (softphone, forwarding, call flows, programmable call
  # control). Each delivery is signed exactly like the messaging API's webhooks
  # (X-SignalHouse-Signature-V1: HMAC-SHA256 over "<timestamp>.<raw body>",
  # keyed with the endpoint's signing secret), so the same verifier checks it.
  #
  # endpoint_data keys (camelCase):
  #   * name: a label, 1-255 characters
  #   * url: where to send events, a public http(s) URL
  #   * failoverUrl (optional): tried when url doesn't accept an event; a
  #     delivery there counts as delivered
  #   * eventTypes: the events to send, e.g. ["call.completed", "call.missed",
  #     "recording.ready"]. Call events: call.ringing, call.answered,
  #     call.completed, call.failed, call.busy, call.no_answer, call.canceled,
  #     call.missed. Also gather.ended, recording.ready, recording.completed,
  #     transcription.completed, conference.created,
  #     conference.participant.joined, conference.participant.left,
  #     conference.ended.
  #   * timeoutSeconds (optional): seconds to wait for a response (1-60,
  #     default 30; at most 10 are used per attempt)
  # An update also takes enabled (false stops deliveries without deleting the
  # endpoint), and failoverUrl: nil removes the failover URL.
  #
  # Routes mounted under /voice/api/v1/webhooks on the Voice service.
  # Accessed via client.voice.webhooks.
  class VoiceWebhooks
    # Sent where an endpoint takes no input. The client always declares JSON,
    # and the Voice service rejects a JSON request with no body.
    EMPTY_BODY = {}.freeze

    def initialize(client, enable_admin)
      @client = client
      @enable_admin = enable_admin
    end

    # POST /voice/api/v1/webhooks/endpoints
    #
    # Register an endpoint. The response includes its signing secret, shown
    # only here and on rotate_endpoint_secret. Roles: api, admin, developer.
    # Returns { success, data: { id, name, url, failoverUrl, eventTypes, enabled,
    # timeoutSeconds, signingSecret, createdAt, updatedAt } } (201).
    #
    # @param endpoint_data [Hash] name, url, failoverUrl, eventTypes, timeoutSeconds (see the class comment)
    # @return [Hash] The response; data is the endpoint with its signing secret
    # @raise [SignalHouseSms::ValidationError] If endpoint_data is missing
    def create_endpoint(endpoint_data:, **opts)
      @client.require_params("endpointData" => endpoint_data)
      @client.request("/voice/api/v1/webhooks/endpoints", method: :post, body: endpoint_data, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /voice/api/v1/webhooks/endpoints
    #
    # List the account's endpoints (without signing secrets).
    # Roles: api, admin, developer, billing, user.
    # Returns { success, data: [{ id, name, url, failoverUrl, eventTypes, enabled,
    # timeoutSeconds, deliveryCount, createdAt, updatedAt }] }.
    #
    # @return [Hash] The response; data is the list of endpoints
    def list_endpoints(**opts)
      @client.request("/voice/api/v1/webhooks/endpoints", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /voice/api/v1/webhooks/endpoints/:id
    #
    # Get one endpoint and its 20 most recent delivery attempts (without its
    # signing secret). Roles: api, admin, developer, billing, user.
    # Returns { success, data: { ...endpoint, deliveries: [{ id, eventId, attempt,
    # responseStatus, deliveredAt }] } }.
    #
    # @param id [String] The endpoint ID
    # @return [Hash] The response; data is the endpoint
    # @raise [SignalHouseSms::ValidationError] If id is missing
    def get_endpoint(id:, **opts)
      @client.require_params("id" => id)
      safe_id = CGI.escape(id.to_s)
      @client.request("/voice/api/v1/webhooks/endpoints/#{safe_id}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # PUT /voice/api/v1/webhooks/endpoints/:id
    #
    # Change an endpoint. Only the fields given change: name, url, failoverUrl
    # (nil removes it), eventTypes (replaces the list), enabled, timeoutSeconds
    # (1-60). Roles: api, admin, developer.
    # Returns { success, data: { ...endpoint } }.
    #
    # @param id [String] The endpoint ID
    # @param endpoint_data [Hash] The changes (see the class comment)
    # @return [Hash] The response; data is the endpoint
    # @raise [SignalHouseSms::ValidationError] If id or endpoint_data is missing
    def update_endpoint(id:, endpoint_data:, **opts)
      @client.require_params("id" => id, "endpointData" => endpoint_data)
      safe_id = CGI.escape(id.to_s)
      @client.request(
        "/voice/api/v1/webhooks/endpoints/#{safe_id}",
        method: :put,
        body: endpoint_data,
        token: opts[:token],
        headers: HttpClient.headers_for(opts)
      )
    end

    # DELETE /voice/api/v1/webhooks/endpoints/:id
    #
    # Delete an endpoint and its delivery history. Roles: api, admin, developer.
    # Returns { success, data: { deleted: true } }.
    #
    # @param id [String] The endpoint ID
    # @return [Hash] The response
    # @raise [SignalHouseSms::ValidationError] If id is missing
    def delete_endpoint(id:, **opts)
      @client.require_params("id" => id)
      safe_id = CGI.escape(id.to_s)
      @client.request("/voice/api/v1/webhooks/endpoints/#{safe_id}", method: :delete, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # POST /voice/api/v1/webhooks/endpoints/:id/rotate-secret
    #
    # Replace an endpoint's signing secret. The old secret stops working
    # immediately. Sends an empty JSON body. Roles: api, admin, developer.
    # Returns { success, data: { id, name, signingSecret } }.
    #
    # @param id [String] The endpoint ID
    # @return [Hash] The response; data carries the new signing secret
    # @raise [SignalHouseSms::ValidationError] If id is missing
    def rotate_endpoint_secret(id:, **opts)
      @client.require_params("id" => id)
      safe_id = CGI.escape(id.to_s)
      @client.request(
        "/voice/api/v1/webhooks/endpoints/#{safe_id}/rotate-secret",
        method: :post,
        body: EMPTY_BODY,
        token: opts[:token],
        headers: HttpClient.headers_for(opts)
      )
    end

    # GET /voice/api/v1/webhooks/deliveries?endpoint_id=&event_id=&page=&limit=
    #
    # List delivery attempts, newest first: the request sent and the response
    # received. Roles: api, admin, developer, billing, user.
    # Returns { success, data: [{ id, webhookEndpointId, eventId, attempt,
    # requestHeaders, requestBody, responseStatus, responseBody, deliveredAt,
    # webhookEndpoint }], page, limit, total }.
    #
    # @param endpoint_id [String, nil] Only deliveries to this endpoint
    # @param event_id [String, nil] Only attempts for this event (the meta.event_id of a delivery)
    # @param page [Integer, nil] Page number, from 1
    # @param limit [Integer, nil] Page size, 1-100 (the service defaults to 20)
    # @return [Hash] The response; data is the page of delivery attempts
    def list_deliveries(endpoint_id: nil, event_id: nil, page: nil, limit: nil, **opts)
      qs = @client.get_query_string(
        endpoint_id: (endpoint_id unless endpoint_id.to_s.empty?),
        event_id: (event_id unless event_id.to_s.empty?),
        page: page,
        limit: limit
      )
      @client.request("/voice/api/v1/webhooks/deliveries#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end
  end
end
