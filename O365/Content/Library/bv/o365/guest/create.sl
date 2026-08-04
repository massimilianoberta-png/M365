namespace: bv.o365.guest
flow:
  name: create
  inputs:
    - graph_base_url:
        default: "${get_sp('bv.o365.graph_base_url')}"
        private: true
    - mail
    - requesterEmail:
        required: true
    - expirationDate:
        required: true
    - displayName
    - companyName:
        required: true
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
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: retrieve_id
          - FAILURE: messages_map
    - get_externalUserState:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${checkUserResponse}'
            - json_path: '$["value"][0]["externalUserState"]'
        publish:
          - externalUserState: '${return_result}'
        navigate:
          - SUCCESS: get_expiration_date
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
          - SUCCESS: get_externalUserState
          - FAILURE: on_failure
    - send_invitation:
        do:
          io.cloudslang.base.http.http_client_post:
            - url: "${graph_base_url + '/invitations'}"
            - headers: "${'Authorization: Bearer ' + auth_token.strip('[]\"')}"
            - body: "${'{\"invitedUserEmailAddress\": \"'+mail+'\",\"invitedUserDisplayName\": \"'+displayName+'\",\"inviteRedirectUrl\": \"https://myapps.microsoft.com\",\"sendInvitationMessage\": true}'}"
            - content_type: application/json
        publish:
          - invitationResponse: '${return_result}'
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: get_id
          - FAILURE: messages_map
    - get_id:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${invitationResponse}'
            - json_path: $.invitedUser.id
        publish:
          - user_id: "${return_result.strip('\"')}"
        navigate:
          - SUCCESS: convert_epoc
          - FAILURE: on_failure
    - update_user:
        do:
          io.cloudslang.base.http.http_client_patch:
            - url: "${graph_base_url + '/users/' + user_id.strip('\"')}"
            - headers: "${'Authorization: Bearer ' + auth_token.strip('[]\"')}"
            - body: "${\"{\"+(f'\"employeeLeaveDateTime\":\"{expirationDate}\"')+',\"otherMails\":[]' + (f',\"officeLocation\": \"{companyName}\"' if companyName else '')+\"}\"}"
            - content_type: application/json
            - userId: '${userId}'
        publish:
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: update_user_othermails
          - FAILURE: messages_map
    - log_user_status:
        do:
          io.cloudslang.base.utils.do_nothing:
            - accountEnabled: '${accountEnabled}'
            - externalUserState: '${externalUserState}'
            - mail: '${mail}'
            - expirationDate: "${(expirationDate if expirationDate else \"\").strip('\"')}"
        publish:
          - status: Failed
          - log: "${f'[NEW-ERR-001] Guest account already exists in Microsoft Entra ID; Guest Email Address: {mail}; Account Status: {accountEnabled}; Invitation Status: {externalUserState}; Expiration Date: {cs_substring((expirationDate if expirationDate else \"\"),0,10)}; No new guest account was created as the account already exists in the directory. Please refer to the account information above for the current account and invitation status.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - update_user_success:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
            - expirationDate: '${expirationDate}'
        publish:
          - status: Success
          - log: "${f'Guest account created successfully; Guest Email Address: {mail}; Expiration Date: {cs_substring((expirationDate if expirationDate else \"\"),0,10)}; An invitation email has been sent to the guest user. The guest user must accept the invitation to complete account activation and gain access to the requested resources.'}"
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
          - EQUALS: send_invitation
          - NOT_EQUALS: get_accountEnabled
          - FAILURE: on_failure
    - sleep:
        do:
          io.cloudslang.base.utils.sleep:
            - seconds: '5'
        navigate:
          - SUCCESS: update_user
          - FAILURE: on_failure
    - get_auth_token:
        do:
          bv.o365.guest.get_auth_token: []
        publish:
          - auth_token
          - http_result: '${token_result}'
        navigate:
          - SUCCESS: encode_url
          - FAILURE: messages_map
    - encode_url:
        do:
          bv.scripts.encode_url:
            - url: "${\"$filter=userType eq 'Guest' and mail eq '\" + mail + \"'&$select=id,displayName,mail,userPrincipalName,userType,accountEnabled,createdDateTime,externalUserState,userType,employeeLeaveDateTime\"}"
        publish:
          - params: '${url_encoded}'
        navigate:
          - SUCCESS: get_user_by_email
    - http_error:
        do:
          io.cloudslang.base.utils.do_nothing:
            - http_result: '${http_result if http_result else ""}'
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${'[NEW-HTTP-001] Guest account creation could not be completed; Guest Email Address: ' + mail + '; '+ http_result}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: FAILURE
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
          - FAILURE: messages_map
    - get_expiration_date:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${checkUserResponse}'
            - json_path: '$["value"][0]["employeeLeaveDateTime"]'
        publish:
          - expirationDate: '${return_result}'
        navigate:
          - SUCCESS: log_user_status
          - FAILURE: on_failure
    - messages_map:
        do:
          bv.scripts.messages_map:
            - http_error: "${(cs_json_query(http_result,'$.error.message')).strip('[]\"')}"
        publish:
          - http_result
        navigate:
          - SUCCESS: http_error
    - on_failure:
        - do_nothing_1:
            do:
              io.cloudslang.base.utils.do_nothing:
                - input_0: Failed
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
        x: 1120
        'y': 920
      start:
        x: 80
        'y': 120
      get_id:
        x: 880
        'y': 520
      update_user_success:
        x: 1320
        'y': 720
        navigate:
          878e1135-068c-9424-63d3-ddbcb26d734c:
            targetId: 4304b1a2-5758-29f9-13b0-43f422dfb439
            port: SUCCESS
      encode_url:
        x: 400
        'y': 120
      messages_map:
        x: 560
        'y': 360
      update_user_othermails:
        x: 1120
        'y': 720
      get_auth_token:
        x: 240
        'y': 120
      log_user_status:
        x: 1120
        'y': 520
        navigate:
          b8c459ee-5ec2-a7d5-d93c-d74902cf4c26:
            targetId: 4304b1a2-5758-29f9-13b0-43f422dfb439
            port: SUCCESS
      convert_epoc:
        x: 880
        'y': 720
      send_invitation:
        x: 880
        'y': 360
      http_error:
        x: 560
        'y': 520
        navigate:
          b2420dae-5185-1124-4b91-9d98dc792d2a:
            targetId: ad51f8bc-2d2d-2986-25b1-fcacfb898d30
            port: SUCCESS
          8e929f82-cd80-2f63-9fb3-d62a7fc02a1d:
            targetId: fa439409-8cd2-d618-fd0e-ddeb133652d3
            port: FAILURE
      get_externalUserState:
        x: 1320
        'y': 120
      get_expiration_date:
        x: 1320
        'y': 320
      sleep:
        x: 880
        'y': 920
      id_equal_to_null:
        x: 880
        'y': 120
      get_accountEnabled:
        x: 1120
        'y': 120
      retrieve_id:
        x: 720
        'y': 120
      get_user_by_email:
        x: 560
        'y': 120
    results:
      FAILURE:
        fa439409-8cd2-d618-fd0e-ddeb133652d3:
          x: 360
          'y': 640
      SUCCESS:
        4304b1a2-5758-29f9-13b0-43f422dfb439:
          x: 1320
          'y': 520
        ad51f8bc-2d2d-2986-25b1-fcacfb898d30:
          x: 680
          'y': 640
