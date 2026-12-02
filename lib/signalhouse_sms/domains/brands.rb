# frozen_string_literal: true

# Brand lookup id: carrier Brand ID (B… or TFNB…), record _id, or internal reference UUID.
# Read/create responses return brandId: null for pending brands — poll GET /brand?id=<record _id>.
module SignalHouseSms
  class Brands
    def initialize(client, multipart_client, _enable_admin)
      @client = client
      @multipart_client = multipart_client
    end

    # GET /brand?... — brandId may be null until carrier assignment; poll by record _id.
    # registration_type optionally filters by "TEN_DLC", "TOLL_FREE", or "SHORT_CODE".
    # Each brand carries `carrierSuspensions` (carrier brand suspension rules; active while liftedAt is null).
    # Each brand also carries `cnamName` (its caller name for numbers, or null; see get_caller_name).
    # current_toll_free_carrier: true, with group_id or subgroup_id, returns only toll-free brands on the group's
    # current toll-free carrier, the ones a new toll-free campaign in that group can use.
    # Each toll-free brand carries tollFree.reviewsBusinessOnSubmit: whether it's reviewed when it's submitted and keeps
    # its business details from then on. A brand reviewed on submit also carries tollFree's businessStructure, industry,
    # contactEmail, contactJobTitle, contactJobLevel and rejectionReason (why it was rejected, or null).
    # search (a String or an Array) narrows the list; every value must match, and each is sent as its own search key.
    # A value is free text or "field:term", where field is brandId, displayName, companyName, ein, email, groupId,
    # subgroupId or referenceId. Free text matches brandId, displayName and companyName on a group or subgroup read,
    # and all eight fields on a staff read of every brand. Each term is 3 to 100 characters; at most 5 values.
    def get_brands(id: nil, subgroup_id: nil, group_id: nil, page: nil, limit: nil, status: nil, registration_type: nil, current_toll_free_carrier: nil, search: nil, **opts)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      qs = @client.get_query_string(id: id, subgroupId: subgroup_id, groupId: group_id, page: page, limit: limit, status: status, registrationType: registration_type,
                                    currentTollFreeCarrier: current_toll_free_carrier, search: HttpClient.repeated(search))
      @client.request("/brand#{qs}", method: :get, token: token, headers: headers)
    end

    # GET /brand/externalvetting/:brandId — brandId path param is a brand lookup id.
    def get_external_vetting(brand_id:, **opts)
      @client.require_params("brandId" => brand_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      @client.request("/brand/externalvetting/#{safe_brand_id}", method: :get, token: token, headers: headers)
    end

    # POST /brand — response brandId may be null until carrier assignment.
    # brand_data may carry an optional complianceScanId (at most 64 characters): the website compliance scan run
    # before submitting. It is stored for Signal House registration analytics and never sent to a registrar or carrier.
    def create_brand(brand_data:, **opts)
      @client.require_params("brandData" => brand_data)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      @client.request("/brand", method: :post, body: brand_data, token: token, headers: headers)
    end

    # POST /brand/toll-free — create a Toll-Free (TFN) brand.
    #
    # registrationType is forced to TOLL_FREE server-side; TFN-specific fields live under
    # brand_data[:tollFree] (businessRegistrationType, legalEntityType, taxId, countryCode,
    # supportPhone, and optional taxIdIssuingCountry / businessDBA / businessWebsite). supportPhone must be
    # E.164 with an optional leading "+" and no spaces, parentheses or hyphens (e.g. "17025550100").
    # For Toll-Free, brandId is a
    # TFNB-prefixed id when assigned; otherwise null — poll by record _id.
    #
    # When get_toll_free_requirements says the group's toll-free brands are reviewed on submit, tollFree also needs
    # businessStructure, industry, contactEmail, contactJobTitle and contactJobLevel, countryCode must be US or CA and
    # state a 2-letter state or province code. Any other group gets 400 if it sends any of the five. Such a brand is
    # DCA_PENDING until it's reviewed, then DCA_ACTIVE, or DCA_REJECTED with tollFree.rejectionReason saying why. Its
    # business details can't change after it's submitted, so a rejected brand is fixed by creating it again.
    # brand_data may carry an optional complianceScanId (at most 64 characters): the website compliance scan run
    # before submitting. It is stored for Signal House registration analytics and never sent to a registrar or carrier.
    def create_toll_free_brand(brand_data:, **opts)
      @client.require_params("brandData" => brand_data)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      @client.request("/brand/toll-free", method: :post, body: brand_data, token: token, headers: headers)
    end

    # GET /brand/toll-free-requirements/:groupId
    # Whether the group's new toll-free brands are reviewed on submit: { groupId, reviewsBusinessOnSubmit }.
    def get_toll_free_requirements(group_id:, **opts)
      @client.require_params("groupId" => group_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_group_id = CGI.escape(group_id.to_s)
      @client.request("/brand/toll-free-requirements/#{safe_group_id}", method: :get, token: token, headers: headers)
    end

    # POST /brand/short-code — create a local Short Code brand in PENDING_APPROVAL for manual review.
    # The route forces registrationType to SHORT_CODE and returns a synchronous 201 record with an
    # SCB-prefixed brandId.
    # brand_data may carry an optional complianceScanId (at most 64 characters): the website compliance scan run
    # before submitting. It is stored for Signal House registration analytics and never sent to a registrar or carrier.
    def create_short_code_brand(brand_data:, **opts)
      @client.require_params("brandData" => brand_data)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      @client.request("/brand/short-code", method: :post, body: brand_data, token: token, headers: headers)
    end

    # POST /brand/approve/:brandId — approve a pending Short Code brand (signalhouse_admin only).
    def approve_short_code_brand(brand_id:, **opts)
      @client.require_params("brandId" => brand_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      @client.request("/brand/approve/#{CGI.escape(brand_id.to_s)}", method: :post, token: token, headers: headers)
    end

    # POST /brand/reject/:brandId — reject a pending Short Code brand with a required customer-visible reason (signalhouse_admin only).
    def reject_short_code_brand(brand_id:, internal_rejection_reason:, **opts)
      @client.require_params("brandId" => brand_id, "internalRejectionReason" => internal_rejection_reason)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      @client.request("/brand/reject/#{CGI.escape(brand_id.to_s)}", method: :post, body: { internalRejectionReason: internal_rejection_reason }, token: token, headers: headers)
    end

    # POST /brand/transfer/:subgroupId
    def transfer_brand(subgroup_id:, brand_ids:, **opts)
      @client.require_params("subgroupId" => subgroup_id, "brandIds" => brand_ids)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_subgroup_id = CGI.escape(subgroup_id.to_s)
      @client.request("/brand/transfer/#{safe_subgroup_id}", method: :post, body: { brandIds: brand_ids }, token: token, headers: headers)
    end

    # Create external vetting for a brand. vetting_provider_id is AEGIS or WMC; vetting_class is STANDARD,
    # ENHANCED, AUTHPLUS, or RCS (AEGIS accepts all four; WMC accepts STANDARD only). additional_data is
    # provider-specific data forwarded to TCR; omit it when there is none.
    #
    # POST /brand/externalvetting/:brandId
    def create_external_vetting(brand_id:, vetting_provider_id:, vetting_class:, additional_data: nil, **opts)
      @client.require_params("brandId" => brand_id, "vettingProviderId" => vetting_provider_id, "vettingClass" => vetting_class)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      body = { vettingProviderId: vetting_provider_id, vettingClass: vetting_class }
      body[:additionalData] = additional_data unless additional_data.nil?
      @client.request("/brand/externalvetting/#{safe_brand_id}", method: :post, body: body, token: token, headers: headers)
    end

    # Import an existing external vetting record for a brand.
    #
    # Unlike create_external_vetting (which orders a new, billable vetting), this attaches a vetting
    # the brand already completed directly with the provider, using the provider-issued vettingId
    # and vettingToken. It is synchronous and not billable. vetting_token is required by some
    # providers (e.g. AEGIS); omit it for providers that do not issue one.
    #
    # POST /brand/externalvetting/import/:brandId
    def import_external_vetting(brand_id:, vetting_provider_id:, vetting_id:, vetting_token: nil, **opts)
      @client.require_params("brandId" => brand_id, "vettingProviderId" => vetting_provider_id, "vettingId" => vetting_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      body = { vettingProviderId: vetting_provider_id, vettingId: vetting_id }
      body[:vettingToken] = vetting_token unless vetting_token.nil?
      @client.request("/brand/externalvetting/import/#{safe_brand_id}", method: :post, body: body, token: token, headers: headers)
    end

    # PUT /brand/:brandId
    # For a Toll-Free brand, pass the editable Toll-Free fields under a :tollFree sub-hash in
    # brand_data (legalEntityType, businessRegistrationType, taxId, countryCode, supportPhone,
    # taxIdIssuingCountry, businessDBA, businessWebsite); supportPhone must be E.164 with an optional
    # leading "+" and no spaces, parentheses or hyphens (e.g. "17025550100"); subgroupId is immutable.
    def update_brand(brand_id:, brand_data:, **opts)
      @client.require_params("brandId" => brand_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      @client.request("/brand/#{safe_brand_id}", method: :put, body: brand_data, token: token, headers: headers)
    end

    # PUT /brand/revet/:brandId
    def revet_brand(brand_id:, **opts)
      @client.require_params("brandId" => brand_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      @client.request("/brand/revet/#{safe_brand_id}", method: :put, token: token, headers: headers)
    end

    # DELETE /brand/:brandId
    def delete_brand(brand_id:, **opts)
      @client.require_params("brandId" => brand_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      @client.request("/brand/#{safe_brand_id}", method: :delete, token: token, headers: headers)
    end

    # GET /brand/appeal/:brandId
    def get_appeal_history(brand_id:, **opts)
      @client.require_params("brandId" => brand_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      @client.request("/brand/appeal/#{safe_brand_id}", method: :get, token: token, headers: headers)
    end

    # GET /brand/feedback/:brandId (TCR identity feedback: why TCR could not verify the brand)
    def get_brand_feedback(brand_id:, **opts)
      @client.require_params("brandId" => brand_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      @client.request("/brand/feedback/#{safe_brand_id}", method: :get, token: token, headers: headers)
    end

    # POST /brand/appeal/:brandId (multipart)
    # When TCR refuses the appeal itself (a 4xx, e.g. code 592 for a brand older than 45 days),
    # the error body is { "error" => "TCR refused the appeal: <reason>", "details" => { "code", "message" } }
    # with TCR's own code and message. Retrying unchanged is refused again.
    def submit_appeal(brand_id:, appeal_categories:, explanation:, file:, **opts)
      @client.require_params("brandId" => brand_id, "appealCategories" => appeal_categories, "explanation" => explanation, "file" => file)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)

      form_data = {}
      form_data["file"] = file
      form_data["appealCategories"] = JSON.generate(appeal_categories)
      form_data["explanation"] = explanation.to_s

      @multipart_client.request("/brand/appeal/#{safe_brand_id}", method: :post, body: form_data, token: token, headers: headers)
    end

    # GET /brand/cnam/:brandId
    # Get a brand's caller name (CNAM) and the numbers it applies to: every number whose caller name comes
    # from this brand (its campaign numbers, numbers it was picked on, and campaign-less numbers of
    # subgroups that use it as their default caller-ID brand).
    # Roles: api, admin, developer, billing, user.
    # Returns { brandId, companyName, cnamName, eligible, numbers: { total, items } }; items lists the first 100.
    def get_caller_name(brand_id:, **opts)
      @client.require_params("brandId" => brand_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      @client.request("/brand/cnam/#{safe_brand_id}", method: :get, token: token, headers: headers)
    end

    # PUT /brand/cnam/:brandId
    # Set a brand's caller name (CNAM). It replaces the caller name on every number whose caller name comes
    # from this brand, names set on a number included, and numbers that later come under the brand get it
    # too. The name may only remove characters from the brand's registered name and must be 1-15 letters,
    # digits, spaces, - or _; the brand must be verified. Numbers are updated at the carrier in the background.
    # Roles: api, admin, developer.
    # Returns { brandId, companyName, cnamName, eligible, numbers: { total, items } }.
    def set_caller_name(brand_id:, name:, **opts)
      @client.require_params("brandId" => brand_id, "name" => name)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      @client.request("/brand/cnam/#{safe_brand_id}", method: :put, body: { name: name }, token: token, headers: headers)
    end

    # DELETE /brand/cnam/:brandId
    # Remove a brand's caller name (CNAM). Numbers that had it go back to the automatic name if their
    # subgroup has caller name auto-apply on, otherwise to no caller name. Names set on a number are kept.
    # Roles: api, admin, developer.
    # Returns { brandId, companyName, cnamName, eligible, numbers: { total, items } }.
    def delete_caller_name(brand_id:, **opts)
      @client.require_params("brandId" => brand_id)
      token = opts[:token]
      headers = HttpClient.headers_for(opts)
      safe_brand_id = CGI.escape(brand_id.to_s)
      @client.request("/brand/cnam/#{safe_brand_id}", method: :delete, token: token, headers: headers)
    end
  end
end
