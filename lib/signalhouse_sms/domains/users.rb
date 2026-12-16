# frozen_string_literal: true

module SignalHouseSms
  class Users
    attr_reader :admin

    def initialize(client, enable_admin)
      @client = client
      @admin = Admin.new(client) if enable_admin
    end

    # GET /user?...
    # group_ids, subgroup_ids and status (String or Array<String>) are staff-only and apply without id or group_id (else a 400):
    # group_ids keeps users whose active group is one of these group IDs, subgroup_ids keeps users whose active group
    # is the parent group of one of these subgroup IDs, status keeps users with one of these statuses (active, inactive).
    # Each is sent as one query key per value.
    def get_users(id: nil, group_id: nil, user_type: nil, group_ids: nil, subgroup_ids: nil, status: nil, **opts)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      qs = @client.get_query_string(id: id, groupId: group_id, userType: user_type,
                                    groupIds: HttpClient.repeated(group_ids),
                                    subgroupIds: HttpClient.repeated(subgroup_ids),
                                    status: HttpClient.repeated(status))
      @client.request("/user#{qs}", method: :get, token: token, headers: headers)
    end

    # POST /user
    def create_user(data:, **opts)
      @client.require_params("data" => data)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      @client.request("/user", method: :post, body: data, token: token, headers: headers)
    end

    # POST /user/serviceuser
    # Customer API keys (role "api") may set "allowedIps" (IPv4/IPv6 addresses or CIDR ranges, max 100)
    # and "allowedCountries" (ISO 3166-1 alpha-2 codes such as "US", max 250); both must match when both are set.
    # "allowedDestinationCountries" (ISO 3166-1 alpha-2, max 250) limits the countries the key can send messages to.
    def create_service_user(data:, **opts)
      @client.require_params("data" => data)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      @client.request("/user/serviceuser", method: :post, body: data, token: token, headers: headers)
    end

    # PUT /user/:id
    # For a customer API key, "allowedIps" / "allowedCountries" / "allowedDestinationCountries" replace its restrictions ([] removes one);
    # this needs an interactive admin or developer session, so an API key cannot change its own.
    # Setting "status" to "inactive" on an API key revokes it permanently: a revoked key cannot be reactivated.
    # A developer may only revoke a customer API key in the developer's active group or change its restrictions, from an interactive
    # session (not a connector token); a developer cannot reactivate a key, change any other field, or update a
    # human user.
    def update_user(id:, data:, **opts)
      @client.require_params("id" => id, "data" => data)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_id = CGI.escape(id.to_s)
      @client.request("/user/#{safe_id}", method: :put, body: data, token: token, headers: headers)
    end

    # DELETE /user/:id
    def delete_user(id:, **opts)
      @client.require_params("id" => id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_id = CGI.escape(id.to_s)
      @client.request("/user/#{safe_id}", method: :delete, token: token, headers: headers)
    end

    # GET /user/:id/notification-preferences
    def get_notification_preferences(id:, **opts)
      @client.require_params("id" => id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_id = CGI.escape(id.to_s)
      @client.request("/user/#{safe_id}/notification-preferences", method: :get, token: token, headers: headers)
    end

    # PUT /user/:id/notification-preferences
    def update_notification_preferences(id:, notification_preferences:, **opts)
      @client.require_params("id" => id, "notificationPreferences" => notification_preferences)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_id = CGI.escape(id.to_s)
      @client.request("/user/#{safe_id}/notification-preferences", method: :put, body: { notificationPreferences: notification_preferences }, token: token, headers: headers)
    end

    class Admin
      def initialize(client)
        @client = client
      end

      # GET /user?email=...&userType=...
      # group_ids keeps users whose active group is one of these group IDs, subgroup_ids keeps users whose active
      # group is the parent group of one of these subgroup IDs, status keeps users with one of these statuses
      # (active, inactive). Each takes a String or Array<String> and is sent as one query key per value.
      # They cannot be combined with email; the API rejects that with a 400.
      def get_users(email: nil, user_type: nil, group_ids: nil, subgroup_ids: nil, status: nil, **opts)
        token = opts[:token]
        headers = HttpClient.headers_for(opts)
        qs = @client.get_query_string(email: email, userType: user_type,
                                      groupIds: HttpClient.repeated(group_ids),
                                      subgroupIds: HttpClient.repeated(subgroup_ids),
                                      status: HttpClient.repeated(status))
        @client.request("/user#{qs}", method: :get, token: token, headers: headers)
      end

      # GET /user/filter-options?search=...&limit=...
      # Group and subgroup options for the admin users list filters, bounded and searchable.
      # search is 3 to 100 characters matched against group and subgroup IDs and names; limit is the maximum
      # options of each kind (1 to 100, default 25).
      def get_user_filter_options(search: nil, limit: nil, **opts)
        token = opts[:token]
        headers = HttpClient.headers_for(opts)
        qs = @client.get_query_string(search: search, limit: limit)
        @client.request("/user/filter-options#{qs}", method: :get, token: token, headers: headers)
      end

      # POST /user/signalhouse
      def create_internal_user(data:, **opts)
        @client.require_params("data" => data)
        token = opts[:token]
        headers = HttpClient.headers_for(opts)
        @client.request("/user/signalhouse", method: :post, body: data, token: token, headers: headers)
      end
    end
  end
end
