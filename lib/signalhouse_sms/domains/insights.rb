# frozen_string_literal: true

module SignalHouseSms
  # AI Insights reads under /insights: reports, what replies were about, and the AI read of one message.
  #
  # Rates in every response are percentages, unrounded. responseRate is replies per 100 sends, so it goes above 100
  # when replies outnumber sends. Text with emphasis is {text, highlights}, each
  # highlight a {start, end} range counted in Unicode code points (end exclusive), so text[start...end] slices it.
  # The routes return 404 until AI Insights is enabled on the API.
  class Insights
    def initialize(client, _enable_admin)
      @client = client
    end

    # GET /insights?groupId=...&level=...&id=...&windowDays=...&startDate=...&endDate=...&dateBounds=...
    # The AI Insights report for one campaign, brand, subgroup or the whole account, over 1, 7 or 30 days: the last
    # ones, or your own dates with start_date and end_date. status is ready with figures, collecting while the scope has
    # too little traffic or history, and disabled when AI Insights are off for the group. Without start_date and
    # end_date, figures come from the hourly report (UTC days); generatedAt says when they were computed. With them,
    # figures are read for your own dates and kept for 1 minute; if they are not read within 3 seconds, the server is
    # too busy to read them, or the read fails, the hourly report comes back instead, with its own window and UTC trend
    # days. With no hourly report yet, a collecting report comes back on your dates.
    # Allowed roles: api, admin, developer, billing, user.
    #
    # @param level [String] What the report covers: "account", "subgroup", "brand" or "campaign"
    # @param group_id [String, nil] The Group ID
    # @param id [String, nil] The subgroup, brand or campaign ID; required below the account level, left out for account
    # @param window_days [Integer, nil] The period in days: 1, 7 or 30; nil uses 7. With the dates, the length they
    #   must span, give or take an hour: send 1 or 30 for a range of that length
    # @param start_date [String, nil] Start of the period on your own dates (ISO-8601 date or timestamp), not in the
    #   future. Send it with end_date, or neither. A date names a whole UTC day; for your own day, send timestamps
    #   with your UTC offset and date_bounds "exact"
    # @param end_date [String, nil] End of the period, inclusive (ISO-8601 date or timestamp): no later than the end of
    #   today, and in "exact" mode not a midnight (end at 23:59:59.999). In "exact" mode its UTC offset sets the days
    #   of the daily trend
    # @param date_bounds [String, nil] "day" (each date widened to its whole UTC day, the default) or "exact" (each
    #   timestamp as sent); only with the dates
    # @return [Hash] The report: level, id, name, registrationType, window, generatedAt, nextRefreshAt, status,
    #   collecting, outlook, confidence, volume, metrics, sentimentSeries, lead, summary, working, hurting, drivers,
    #   recommendations, templates, campaignsToWatch
    # @raise [SignalHouseSms::ValidationError] If level is missing
    def get_insight_report(level:, group_id: nil, id: nil, window_days: nil, start_date: nil, end_date: nil,
                           date_bounds: nil, **opts)
      @client.require_params("level" => level)
      qs = @client.get_query_string(groupId: group_id, level: level, id: id, windowDays: window_days,
                                    startDate: start_date, endDate: end_date, dateBounds: date_bounds)
      @client.request("/insights#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /insights/replies?groupId=...&startDate=...&endDate=...
    # What the replies in a date range were about, with the same filters as get_analytics: counts, reply sentiment,
    # themes by intent and up to 3 notable items, read live on every request. status is ready from 200 scored replies,
    # collecting below that, and disabled when AI Insights are off for the group.
    # Allowed roles: api, admin, developer, billing, user.
    #
    # @param group_id [String, nil] The Group ID
    # @param start_date [String, nil] Start of the range (ISO-8601 date or timestamp); required by the API
    # @param end_date [String, nil] End of the range (ISO-8601 date or timestamp); required by the API. The range is at most 31 days.
    # @param date_bounds [String, nil] "day" (each date widened to its whole UTC day, the default) or "exact" (each timestamp as sent)
    # @param subgroup_id [String, Array<String>, nil] Filter by subgroup; an array is sent comma-separated
    # @param brand_id [String, Array<String>, nil] Filter by brand; an array is sent comma-separated
    # @param campaign_id [String, Array<String>, nil] Filter by campaign; an array is sent comma-separated
    # @param phone_number [String, Array<String>, nil] Filter by your sending number; an array is sent comma-separated
    # @param carrier [String, Array<String>, nil] Filter replies by carrier; each name is sent as its own key, because a
    #   comma is read as part of the carrier name
    # @param channel [String, Array<String>, nil] tenDLC, virtualLongCode, alphanumeric, tollFree, shortCode or p2p; an array is sent comma-separated
    # @param region [String, Array<String>, nil] Filter by region, as on get_analytics
    # @return [Hash] The summary: range, generatedAt, status, scope, replies, responses, optOuts, scoredReplies,
    #   sentiment, themes, notable
    def get_reply_insights(group_id: nil, start_date: nil, end_date: nil, date_bounds: nil, subgroup_id: nil, brand_id: nil,
                           campaign_id: nil, phone_number: nil, carrier: nil, channel: nil, region: nil, **opts)
      qs = @client.get_query_string(groupId: group_id, startDate: start_date, endDate: end_date, dateBounds: date_bounds,
                                    subgroupId: subgroup_id, brandId: brand_id, campaignId: campaign_id,
                                    phoneNumber: phone_number, carrier: HttpClient.repeated(carrier), channel: channel,
                                    region: region)
      @client.request("/insights/replies#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /insights/message?groupId=...&id=...
    # The AI read of one message, made live on every request. A reply gets its intent and, when matched, the message it
    # answered; a sent message gets its template's figures for the last 7 days and the traits that work for or against
    # it. status is ready or disabled.
    # Allowed roles: api, admin, developer, billing, user.
    #
    # @param id [String] The message's _id
    # @param group_id [String, nil] The Group ID
    # @return [Hash] The read: messageId, direction, status, campaignId, campaignName, registrationType, intent,
    #   inReplyTo, template, traits
    # @raise [SignalHouseSms::ValidationError] If id is missing
    def get_message_insight(id:, group_id: nil, **opts)
      @client.require_params("id" => id)
      qs = @client.get_query_string(groupId: group_id, id: id)
      @client.request("/insights/message#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /insights/voice
    # What needs attention on a group's calls in a period, against the period before it: alerts, worst first, and a short
    # AI summary of them. status is ready, collecting while the period has fewer than minCalls calls, and disabled when
    # voice insights are off for the group.
    # Allowed roles: api, admin, developer, billing, user.
    #
    # @param group_id [String, nil] The Group ID
    # @param start_date [String, nil] Start of the period (ISO-8601 date or timestamp). Required by the API. A timestamp
    #   is used as sent; a date names its whole UTC day
    # @param end_date [String, nil] End of the period, inclusive (ISO-8601 date or timestamp). Required by the API
    # @param previous_start_date [String, nil] Start of the period to compare with. Send it with previous_end_date, or
    #   neither. nil: the same length of time just before start_date
    # @param previous_end_date [String, nil] End of the period to compare with, inclusive; before start_date
    # @param direction [String, nil] Only "INBOUND" or "OUTBOUND" calls. nil: both
    # @param call_source [String, nil] Filter by call source, a comma-separated list like "AI_VOICE,WEBRTC"
    # @param subgroup_id [String, nil] Filter by subgroup
    # @param number [String, nil] Filter by phone number: matches part of either side of the call
    # @param carrier [String, nil] Filter by carrier
    # @return [Hash] The read: status, groupId, range, generatedAt, totalCalls, minCalls, compared, summary, alerts
    def get_voice_insights(group_id: nil, start_date: nil, end_date: nil, previous_start_date: nil, previous_end_date: nil,
                           direction: nil, call_source: nil, subgroup_id: nil, number: nil, carrier: nil, **opts)
      qs = @client.get_query_string(groupId: group_id, startDate: start_date, endDate: end_date,
                                    previousStartDate: previous_start_date, previousEndDate: previous_end_date,
                                    direction: direction, callSource: call_source, subgroupId: subgroup_id,
                                    number: number, carrier: carrier)
      @client.request("/insights/voice#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end
  end
end
