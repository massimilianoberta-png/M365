namespace: bv.o365.guest
flow:
  name: reinvite
  inputs:
    - graph_base_url:
        default: "${get_sp('bv.o365.graph_base_url')}"
        private: true
    - mail
    - requesterEmail:
        required: true
    - expirationDate:
        required: false
  workflow:
    - start:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
            - displayName: '${displayName}'
            - expirationDate: '${expirationDate}'
            - companyName: '${companyName}'
            - requesterEmail: '${requesterEmail}'
        publish:
          - mail
          - displayName
          - expirationDate
          - companyName
          - requesterEmail
        navigate:
          - SUCCESS: get_auth_token
          - FAILURE: on_failure
    - convert_epoc:
        do:
          bv.scripts.convert_epoc:
            - epocDateTime: '${expirationDate}'
        publish:
          - expirationDate: '${UTCDateTime}'
        navigate:
          - SUCCESS: sleep
    - get_user_by_email:
        do:
          io.cloudslang.base.http.http_client_get:
            - url: "${graph_base_url+'/users?'+params}"
            - headers: "${'Authorization: Bearer ' + auth_token}"
            - content_type: application/json
        publish:
          - checkUserResponse: '${return_result}'
          - http_error: '${return_result}'
        navigate:
          - SUCCESS: retrieve_id
          - FAILURE: http_error
    - get_externalUserState:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${checkUserResponse}'
            - json_path: '$["value"][0]["externalUserState"]'
        publish:
          - externalUserState: "${return_result.strip('\"')}"
        navigate:
          - SUCCESS: string_equals
          - FAILURE: on_failure
    - retrieve_id:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${checkUserResponse}'
            - json_path: '$["value"]'
        publish:
          - check_value: '${return_result}'
        navigate:
          - SUCCESS: id_equal_to_null
          - FAILURE: on_failure
    - get_accountEnabled:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${checkUserResponse}'
            - json_path: '$["value"][0]["accountEnabled"]'
        publish:
          - accountEnabled: '${return_result}'
        navigate:
          - SUCCESS: is_true
          - FAILURE: on_failure
    - send_invitation:
        do:
          io.cloudslang.base.http.http_client_post:
            - url: "${graph_base_url + '/invitations'}"
            - headers: "${'Authorization: Bearer ' + auth_token.strip('[]\"')}"
            - body: "${'{\"invitedUserEmailAddress\": \"'+mail+'\",\"invitedUserDisplayName\": \"'+displayName+'\",\"inviteRedirectUrl\": \"https://myapps.microsoft.com\",\"sendInvitationMessage\": true, \"resetRedemption\": '+reset+'}'}"
            - content_type: application/json
        publish:
          - invitationResponse: '${return_result}'
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: get_id
          - FAILURE: http_error
    - get_id:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${invitationResponse}'
            - json_path: $.invitedUser.id
        publish:
          - user_id: "${return_result.strip('\"')}"
        navigate:
          - SUCCESS: is_null
          - FAILURE: on_failure
    - update_user:
        do:
          io.cloudslang.base.http.http_client_patch:
            - url: "${graph_base_url + '/users/' + user_id.strip('\"')}"
            - headers: "${'Authorization: Bearer ' + auth_token.strip('[]\"')}"
            - body: "${\"{\"+(f'\"otherMails\":[]' if requesterEmail else '')+(f'\",employeeLeaveDateTime\":\"{expirationDate}\"' if expirationDate else '')+ \"}\"}"
            - content_type: application/json
            - userId: '${userId}'
        publish:
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: update_user_othermails
          - FAILURE: http_error
    - guest_user_not_exists:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[REI-ERR-001] Guest account reinvitation could not be completed; Guest Email Address: {mail}; No guest account was found for the provided email address. The account may have already been deleted or the email address may be incorrect. Please verify the details and submit a new request if required.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - update_user_success:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
        publish:
          - status: Success
          - log: "${f'Guest account reinvitation completed successfully; Guest Email Address: {mail}; A new invitation email has been sent to the guest user. The user must accept the invitation to proceed.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - id_equal_to_null:
        do:
          io.cloudslang.base.json.equals:
            - json_input1: '${check_value}'
            - json_input2: '[]'
        publish: []
        navigate:
          - EQUALS: guest_user_not_exists
          - NOT_EQUALS: get_accountEnabled
          - FAILURE: on_failure
    - sleep:
        do:
          io.cloudslang.base.utils.sleep:
            - seconds: '2'
        navigate:
          - SUCCESS: update_user
          - FAILURE: on_failure
    - get_auth_token:
        do:
          bv.o365.guest.get_auth_token: []
        publish:
          - auth_token
        navigate:
          - SUCCESS: encode_url
          - FAILURE: http_error
    - encode_url:
        do:
          bv.scripts.encode_url:
            - url: "${\"$filter=mail eq '\" + mail + \"' and userType eq 'Guest'&$select=id,displayName,mail,userPrincipalName,userType,accountEnabled,createdDateTime,externalUserState,userType,externalUserStateChangeDateTime\"}"
        publish:
          - params: '${url_encoded}'
        navigate:
          - SUCCESS: get_user_by_email
    - http_error:
        do:
          io.cloudslang.base.utils.do_nothing:
            - http_result: "${(cs_json_query(http_result,'$.error.message')).strip('[]\"')}"
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[REI-HTTP-001] Guest account reinvitation could not be completed; Guest Email Address: {mail}; Reason: {http_result}'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: FAILURE
    - is_true:
        do:
          io.cloudslang.base.utils.is_true:
            - bool_value: '${accountEnabled}'
        navigate:
          - 'TRUE': get_externalUserState
          - 'FALSE': guest_user_disabled
    - guest_user_disabled:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[REI-ERR-002] Guest account reinvitation could not be completed; Guest Email Address: {mail}; The guest user is disabled, restore it before to reinvite.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - externalUserStateChangeDateTime:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${checkUserResponse}'
            - json_path: '$["value"][0]["externalUserStateChangeDateTime"]'
        publish:
          - externalUserStateChangeDateTime: "${return_result.strip('[]\"')}"
        navigate:
          - SUCCESS: days_diff
          - FAILURE: on_failure
    - days_diff:
        do:
          bv.scripts.days_diff:
            - date: '${externalUserStateChangeDateTime}'
        publish:
          - days
          - reset: '${cs_to_lower(str(int(days.strip() or 0) > 30))}'
        navigate:
          - SUCCESS: send_invitation
    - string_equals:
        do:
          io.cloudslang.base.strings.string_equals:
            - first_string: '${externalUserState}'
            - second_string: PendingAcceptance
        navigate:
          - SUCCESS: display_name
          - FAILURE: guest_user_not_pending
    - guest_user_not_pending:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
            - externalUserState: '${externalUserState}'
        publish:
          - status: Failed
          - log: "${f'[REI-ERR-003] Guest account reinvitation could not be completed; Guest Email Address: {mail}; Invitation Status: {externalUserState}; The guest user has already accepted the invitation. No new invitation was sent.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - is_null:
        do:
          io.cloudslang.base.utils.is_null:
            - variable: '${expirationDate}'
        navigate:
          - IS_NULL: sleep
          - IS_NOT_NULL: convert_epoc
    - update_user_othermails:
        do:
          io.cloudslang.base.http.http_client_patch:
            - url: "${graph_base_url + '/users/' + user_id.strip('\"')}"
            - headers: "${'Authorization: Bearer ' + auth_token.strip('[]\"')}"
            - body: "${'{\"otherMails\":[\"'+ requesterEmail +'\"]}'}"
            - content_type: application/json
            - userId: '${userId}'
        publish:
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: update_user_success
          - FAILURE: http_error
    - display_name:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${checkUserResponse}'
            - json_path: '$["value"][0]["displayName"]'
        publish:
          - displayName: "${return_result.strip('[]\"')}"
        navigate:
          - SUCCESS: externalUserStateChangeDateTime
          - FAILURE: on_failure
    - on_failure:
        - do_nothing_1:
            do:
              io.cloudslang.base.utils.do_nothing:
                - input_0: Exception
                - input_1: Generic Error
            publish:
              - status: '${input_0}'
              - log: '${input_1}'
  outputs:
    - status: '${status}'
    - log: '${log}'
  results:
    - FAILURE
    - SUCCESS
extensions:
  graph:
    steps:
      update_user:
        x: 1400
        'y': 760
      start:
        x: 80
        'y': 120
      is_true:
        x: 1240
        'y': 120
      get_id:
        x: 1880
        'y': 760
      update_user_success:
        x: 1080
        'y': 760
        navigate:
          878e1135-068c-9424-63d3-ddbcb26d734c:
            targetId: 4304b1a2-5758-29f9-13b0-43f422dfb439
            port: SUCCESS
      externalUserStateChangeDateTime:
        x: 1880
        'y': 120
      encode_url:
        x: 400
        'y': 120
      display_name:
        x: 1720
        'y': 120
      guest_user_disabled:
        x: 1240
        'y': 320
        navigate:
          2aec1ed2-8ca1-5a3a-d2c1-31d47ca95554:
            targetId: 4304b1a2-5758-29f9-13b0-43f422dfb439
            port: SUCCESS
      update_user_othermails:
        x: 1240
        'y': 760
      get_auth_token:
        x: 240
        'y': 120
      convert_epoc:
        x: 1760
        'y': 600
      days_diff:
        x: 1880
        'y': 360
      string_equals:
        x: 1560
        'y': 120
      send_invitation:
        x: 1880
        'y': 480
      http_error:
        x: 560
        'y': 480
        navigate:
          1489649b-e79b-1238-e384-ef81cf7bc685:
            targetId: 0b63c8ef-52b7-3c0b-2ec8-f01dfb3865e6
            port: SUCCESS
          481b9ad1-494d-1c50-580d-f70e7d889683:
            targetId: fa439409-8cd2-d618-fd0e-ddeb133652d3
            port: FAILURE
      get_externalUserState:
        x: 1400
        'y': 120
      guest_user_not_exists:
        x: 880
        'y': 320
        navigate:
          b8c459ee-5ec2-a7d5-d93c-d74902cf4c26:
            targetId: 4304b1a2-5758-29f9-13b0-43f422dfb439
            port: SUCCESS
      sleep:
        x: 1560
        'y': 760
      id_equal_to_null:
        x: 880
        'y': 120
      is_null:
        x: 1760
        'y': 760
      get_accountEnabled:
        x: 1080
        'y': 120
      guest_user_not_pending:
        x: 1560
        'y': 320
        navigate:
          b3e0d12d-dc0c-bc9a-f959-113f9131fcc3:
            targetId: 4304b1a2-5758-29f9-13b0-43f422dfb439
            port: SUCCESS
      retrieve_id:
        x: 720
        'y': 120
      get_user_by_email:
        x: 560
        'y': 120
    results:
      FAILURE:
        fa439409-8cd2-d618-fd0e-ddeb133652d3:
          x: 320
          'y': 480
      SUCCESS:
        4304b1a2-5758-29f9-13b0-43f422dfb439:
          x: 880
          'y': 760
        0b63c8ef-52b7-3c0b-2ec8-f01dfb3865e6:
          x: 560
          'y': 680
