namespace: bv.o365.guest
flow:
  name: extend
  inputs:
    - graph_base_url:
        default: "${get_sp('bv.o365.graph_base_url')}"
        private: true
    - mail
    - requesterEmail
    - expirationDate
  workflow:
    - start:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
            - expirationDate: '${expirationDate}'
        publish:
          - mail
          - expirationDate
        navigate:
          - SUCCESS: get_auth_token
          - FAILURE: on_failure
    - update_user_success:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
            - expirationDate: '${expirationDate}'
        publish:
          - status: Success
          - log: "${f'Guest account validity has been extended successfully; Guest Email Address: {mail}; New Expiration Date: {cs_substring(expirationDate,0,10)}; The guest account expiration date has been updated as requested.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - encode_url:
        do:
          bv.scripts.encode_url:
            - url: "${\"$filter=userType eq 'Guest' and mail eq '\" + mail + \"'&$select=id,displayName,mail,userPrincipalName,userType,accountEnabled,createdDateTime,externalUserState,userType\"}"
        publish:
          - params: '${url_encoded}'
        navigate:
          - SUCCESS: get_user_by_email
    - get_auth_token:
        do:
          bv.o365.guest.get_auth_token:
            - graph_base_url: '${graph_base_url}'
        publish:
          - auth_token
          - http_result: '${token_result}'
        navigate:
          - SUCCESS: encode_url
          - FAILURE: http_error
    - log_user_status:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[EXT-ERR-001] Guest account expiration update could not be completed; Guest Email Address: {mail}; No guest account was found for the provided email address. The account may have been deleted previously or the submitted email address may be incorrect. Please verify the email address and submit a new request if required.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - retrieve_value:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${checkUserResponse}'
            - json_path: '$["value"]'
        publish:
          - check_value: '${return_result}'
        navigate:
          - SUCCESS: id_equals_to_null
          - FAILURE: on_failure
    - id_equals_to_null:
        do:
          io.cloudslang.base.json.equals:
            - json_input1: '${check_value}'
            - json_input2: '[]'
        publish: []
        navigate:
          - EQUALS: log_user_status
          - NOT_EQUALS: retrieve_id
          - FAILURE: on_failure
    - retrieve_id:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${check_value}'
            - json_path: '$[0].id'
        publish:
          - user_id: "${return_result.strip('\"')}"
        navigate:
          - SUCCESS: convert_epoc
          - FAILURE: on_failure
    - get_user_by_email:
        do:
          io.cloudslang.base.http.http_client_get:
            - url: "${graph_base_url + '/users?' + params}"
            - headers: "${'Authorization: Bearer ' + auth_token}"
            - content_type: application/json
        publish:
          - checkUserResponse: '${return_result}'
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: retrieve_value
          - FAILURE: http_error
    - convert_epoc:
        do:
          bv.scripts.convert_epoc:
            - epocDateTime: '${expirationDate}'
        publish:
          - expirationDate: '${UTCDateTime}'
        navigate:
          - SUCCESS: update_user
    - update_user:
        do:
          io.cloudslang.base.http.http_client_patch:
            - url: "${graph_base_url + '/users/' + user_id}"
            - headers: "${'Authorization: Bearer ' + auth_token}"
            - body: "${'{\"otherMails\":[], \"employeeLeaveDateTime\": \"' + expirationDate + '\"}'}"
            - content_type: application/json
        publish:
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: update_user_othermails
          - FAILURE: http_error
    - http_error:
        do:
          io.cloudslang.base.utils.do_nothing:
            - http_result: "${(cs_json_query(http_result,'$.error.message')).strip('[]\"')}"
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[EXT-HTTP-001] Guest account expiration update could not be completed; Guest Email Address: {mail}; Reason: ' + http_result}"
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
          - FAILURE: http_error
    - on_failure:
        - do_nothing:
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
    - SUCCESS
    - FAILURE
extensions:
  graph:
    steps:
      update_user:
        x: 640
        'y': 600
      start:
        x: 80
        'y': 80
      update_user_success:
        x: 640
        'y': 400
        navigate:
          236af11b-c550-12db-f4b9-f26b581f40ae:
            targetId: f80590cd-d0a3-cd6a-789d-65e018f044d9
            port: SUCCESS
      encode_url:
        x: 440
        'y': 80
      update_user_othermails:
        x: 440
        'y': 600
      get_auth_token:
        x: 280
        'y': 80
      log_user_status:
        x: 640
        'y': 240
        navigate:
          55eca639-2a92-fc5d-2117-57f0a58e35e6:
            targetId: f80590cd-d0a3-cd6a-789d-65e018f044d9
            port: SUCCESS
      convert_epoc:
        x: 840
        'y': 600
      retrieve_value:
        x: 840
        'y': 80
      id_equals_to_null:
        x: 840
        'y': 240
      http_error:
        x: 280
        'y': 320
        navigate:
          137ac6f1-88c3-b1b3-2002-8145d63da8f5:
            targetId: b2b51e66-29dd-0f5d-8e9e-9dd699740e62
            port: SUCCESS
          d1801bdc-51a3-4f77-9405-648181fe6c16:
            targetId: 70f6080a-a30b-7a3b-c851-8e81a8c1b2d2
            port: FAILURE
      retrieve_id:
        x: 840
        'y': 440
      get_user_by_email:
        x: 640
        'y': 80
    results:
      SUCCESS:
        f80590cd-d0a3-cd6a-789d-65e018f044d9:
          x: 440
          'y': 320
        b2b51e66-29dd-0f5d-8e9e-9dd699740e62:
          x: 280
          'y': 520
      FAILURE:
        70f6080a-a30b-7a3b-c851-8e81a8c1b2d2:
          x: 120
          'y': 320
