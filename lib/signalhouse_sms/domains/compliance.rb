# frozen_string_literal: true

module SignalHouseSms
  # Compliance cases under /compliance. Signal House opens a case when a carrier suspends one of your objects, a carrier
  # escalates a message, or Signal House needs something from you. You read your cases, answer their requirements and
  # upload files; only Signal House opens, works and closes them.
  class Compliance
    def initialize(client, multipart_client, _enable_admin)
      @client = client
      @multipart_client = multipart_client
    end

    # GET /compliance/cases — the compliance cases you can see, newest first. counts.waitingOnYou is the open cases
    # with requirements still to answer. Roles: api, admin, developer, billing, user.
    #
    # @param group_id [String, nil] A group you can view; nil uses your active group
    # @param status [String, nil] OPEN, LIFT_REQUESTED or CLOSED
    # @param stage [String, nil] new, customer, ready, lift_requested or closed
    # @param object_type [String, nil] CAMPAIGN, BRAND, NUMBER, RCS_AGENT or SUBGROUP
    # @param object_id [String, nil] The object's id
    # @param subgroup_id [String, nil] Only cases in this subgroup
    # @param suspended [Boolean, nil] true for cases with an open suspension, false for the rest
    # @param from [String, nil] Opened on or after this ISO 8601 time
    # @param to [String, nil] Opened on or before this ISO 8601 time
    # @param sort [String, nil] createdAt (the API default), fixBy or severity
    # @param page [Integer, nil] Page number, from 1
    # @param limit [Integer, nil] Cases per page, 1-200
    # @return [Hash] {data, total, page, limit, totalPages, counts: {open, waitingOnYou}}
    def get_cases(group_id: nil, status: nil, stage: nil, object_type: nil, object_id: nil, subgroup_id: nil, suspended: nil,
                  from: nil, to: nil, sort: nil, page: nil, limit: nil, **opts)
      qs = @client.get_query_string(groupId: group_id, status: status, stage: stage, objectType: object_type, objectId: object_id,
                                    subgroupId: subgroup_id, suspended: suspended, from: from, to: to, sort: sort, page: page, limit: limit)
      @client.request("/compliance/cases#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /compliance/cases/:caseId — one compliance case: its stage, suspensions, tickets and requirements.
    # Roles: api, admin, developer, billing, user.
    #
    # @param case_id [String] The case (e.g. "CASE-12")
    # @return [Hash] The case
    # @raise [SignalHouseSms::ValidationError] If case_id is missing
    def get_case(case_id:, **opts)
      @client.require_params("caseId" => case_id)
      safe_case_id = CGI.escape(case_id.to_s)
      @client.request("/compliance/cases/#{safe_case_id}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # PUT /compliance/cases/:caseId/requirements/:requirementId — answer one requirement with a note, files, or both.
    # A RECORDS requirement needs a file or a note. Roles: api, admin, developer, user.
    #
    # @param case_id [String] The case (e.g. "CASE-12")
    # @param requirement_id [String] The requirement (e.g. "CASE-12-1")
    # @param answer [String, nil] What you did, up to 2,000 characters
    # @param file_ids [Array<String>, nil] Up to 10 fileIds from upload_file, on this case
    # @return [Hash] The case
    # @raise [SignalHouseSms::ValidationError] If case_id or requirement_id is missing
    def answer_requirement(case_id:, requirement_id:, answer: nil, file_ids: nil, **opts)
      @client.require_params("caseId" => case_id, "requirementId" => requirement_id)
      safe_case_id = CGI.escape(case_id.to_s)
      safe_requirement_id = CGI.escape(requirement_id.to_s)
      body = { answer: answer, fileIds: file_ids }.compact
      @client.request("/compliance/cases/#{safe_case_id}/requirements/#{safe_requirement_id}", method: :put, body: body, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # POST /compliance/files (multipart) — upload a file to a compliance case (CSV, XLSX, PDF, PNG, JPG or TXT, up to
    # 10 MB). Pass the returned fileId in file_ids when you answer the requirement. Roles: api, admin, developer, user.
    #
    # file may be a file hash ({ filename:, io:, content_type: }) or any value the multipart client accepts for the
    # "file" field.
    #
    # @param case_id [String] The case the file answers
    # @param file [Hash, Object] The file
    # @param requirement_id [String, nil] The requirement the file answers
    # @return [Hash] {fileId, fileName, mimeType, size}
    # @raise [SignalHouseSms::ValidationError] If case_id or file is missing
    def upload_file(case_id:, file:, requirement_id: nil, **opts)
      @client.require_params("caseId" => case_id, "file" => file)
      form_data = { "caseId" => case_id.to_s }
      form_data["requirementId"] = requirement_id.to_s unless requirement_id.nil? || requirement_id.to_s.empty?
      form_data["file"] = file
      @multipart_client.request("/compliance/files", method: :post, body: form_data, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /compliance/files/:fileId — download a compliance file. Roles: api, admin, developer, billing, user.
    #
    # @param file_id [String] The fileId upload_file returned
    # @return [Hash] The download; a body that is not JSON comes back as data["rawBody"], the file bytes
    # @raise [SignalHouseSms::ValidationError] If file_id is missing
    def get_file(file_id:, **opts)
      @client.require_params("fileId" => file_id)
      safe_file_id = CGI.escape(file_id.to_s)
      @client.request("/compliance/files/#{safe_file_id}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /compliance/measures — one entity's compliance measures for a range: counts, the period before, each measure
    # against Signal House's lines, the 7-day health, the standing and, for your group, the open items.
    # Roles: api, admin, developer, billing, user.
    #
    # @param group_id [String, nil] A group you can view; nil uses your active group
    # @param scope [String, nil] group (the API default), subgroup, brand, campaign or number
    # @param id [String, nil] The subgroup, brand, campaign or number; required unless scope is group
    # @param days [String, nil] today, 7 (the API default), 30 or 90; each counts today
    # @param children [String, nil] Also break the entity down by subgroup, brand, campaign or number
    # @param children_sort_by [String, nil] With children: name, standing, outbound, spamReportedNumbers, optOutRate,
    #   carrierFilteringRate, flaggedRate or optOutSends
    # @param children_sort_order [String, nil] Direction of children_sort_by: asc or desc (the API default)
    # @param include_calling_tables [Boolean, nil] true also returns calling: the numbers that placed calls, riskiest
    #   first, and the same calls per subgroup
    # @return [Hash] {scope, id, groupId, days, window, updatedAt, entity, messaging, voice, health, standing, openItems?, children?, calling?}
    def get_measures(group_id: nil, scope: nil, id: nil, days: nil, children: nil, children_sort_by: nil, children_sort_order: nil, include_calling_tables: nil, **opts)
      qs = @client.get_query_string(groupId: group_id, scope: scope, id: id, days: days, children: children, childrenSortBy: children_sort_by,
                                    childrenSortOrder: children_sort_order, includeCallingTables: include_calling_tables)
      @client.request("/compliance/measures#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /compliance/measures/series — daily message counts for one entity and its group, for a trend chart, with the
    # entity's suspensions in the range. Roles: api, admin, developer, billing, user.
    #
    # @param group_id [String, nil] A group you can view; nil uses your active group
    # @param scope [String, nil] group (the API default), subgroup, brand, campaign or number
    # @param id [String, nil] The subgroup, brand, campaign or number; required unless scope is group
    # @param days [String, nil] 14, 30 (the API default) or 90
    # @return [Hash] {scope, id, days, points, lines, suspensions}
    def get_measure_series(group_id: nil, scope: nil, id: nil, days: nil, **opts)
      qs = @client.get_query_string(groupId: group_id, scope: scope, id: id, days: days)
      @client.request("/compliance/measures/series#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /compliance/statuses — the compliance standing of each item on one page of a list, from one request. Numbers
    # also return calls: {places, blocked, labels}. Roles: api, admin, developer, billing, user.
    #
    # @param level [String] subgroup, brand, campaign or number
    # @param ids [Array<String>] Up to 100 ids of that level, sent as one comma-separated value
    # @param group_id [String, nil] A group you can view; nil uses your active group
    # @param days [String, nil] today, 7 (the API default), 30 or 90
    # @return [Hash] {days, statuses}, keyed by id
    # @raise [SignalHouseSms::ValidationError] If level or ids is missing
    def get_statuses(level:, ids:, group_id: nil, days: nil, **opts)
      @client.require_params("level" => level, "ids" => ids)
      qs = @client.get_query_string(groupId: group_id, level: level, ids: Array(ids).join(","), days: days)
      @client.request("/compliance/statuses#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end

    # GET /compliance/flagged — the messages Signal House's content check stopped before sending, newest first. The
    # recipient shows only its last 4 digits. Roles: api, admin, developer, billing, user.
    #
    # @param group_id [String, nil] A group you can view; nil uses your active group
    # @param days [String, nil] today, 7 (the API default), 30 or 90
    # @param category [String, nil] Only this reason, for example Phishing
    # @param page [Integer, nil] Page number, from 1
    # @param limit [Integer, nil] Messages per page, 1-100
    # @return [Hash] {data, total, page, limit, totalPages, categories, counts}
    def get_flagged_messages(group_id: nil, days: nil, category: nil, page: nil, limit: nil, **opts)
      qs = @client.get_query_string(groupId: group_id, days: days, category: category, page: page, limit: limit)
      @client.request("/compliance/flagged#{qs}", method: :get, token: opts[:token], headers: HttpClient.headers_for(opts))
    end
  end
end
