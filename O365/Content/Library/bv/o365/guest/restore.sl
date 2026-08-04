namespace: bv.o365.guest
flow:
  name: restore
  inputs:
    - graph_base_url:
        default: "${get_sp('bv.o365.graph_base_url')}"
        private: true
        required: true
    - mail
    - requesterEmail
    - expirationDate:
        required: true
  workflow:
    - start:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
        publish:
          - mail
        navigate:
          - SUCCESS: get_auth_token
          - FAILURE: on_failure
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
    - encode_url:
        do:
          bv.scripts.encode_url:
            - url: "${\"$filter=userType eq 'Guest' and mail eq '\" + mail + \"'&$select=id,displayName,mail,userPrincipalName,userType,accountEnabled,createdDateTime,userType\"}"
        publish:
          - params: '${url_encoded}'
        navigate:
          - SUCCESS: get_user_by_email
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
    - http_error:
        do:
          io.cloudslang.base.utils.do_nothing:
            - http_result: "${(cs_json_query(http_result,'$.error.message')).strip('[]\"')}"
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[RES-HTTP-001] Guest account restoration could not be completed; Guest Email Address: {mail}; Reason: {http_result}'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: FAILURE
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
    - id_equals_to_null_recycle:
        do:
          io.cloudslang.base.json.equals:
            - json_input1: '${check_value}'
            - json_input2: '[]'
        publish: []
        navigate:
          - EQUALS: log_user_status_recycle
          - NOT_EQUALS: retrieve_id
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
    - is_true:
        do:
          io.cloudslang.base.utils.is_true:
            - bool_value: '${accountEnabled}'
        navigate:
          - 'TRUE': log_user_status
          - 'FALSE': update_user
    - log_user_status:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[RES-ERR-001] Guest account restoration could not be completed; Guest Email Address: {mail}; The guest account could not be restored because it is already active or no longer available for recovery.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - encode_url_recycle:
        do:
          bv.scripts.encode_url:
            - url: "${\"$filter=userType eq 'Guest' and mail eq '\" + mail + \"'&$select=id,displayName,mail,userPrincipalName,userType,accountEnabled,createdDateTime,userType\"}"
        publish:
          - params: '${url_encoded}'
        navigate:
          - SUCCESS: get_user_by_email_recycle
    - get_user_by_email_recycle:
        do:
          io.cloudslang.base.http.http_client_get:
            - url: "${graph_base_url + '/directory/deletedItems/microsoft.graph.user?' + params}"
            - headers: "${'Authorization: Bearer ' + auth_token}"
            - content_type: application/json
        publish:
          - checkUserResponse: '${return_result}'
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: retrieve_value_recycle
          - FAILURE: http_error
    - retrieve_value_recycle:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${checkUserResponse}'
            - json_path: '$["value"]'
        publish:
          - check_value: '${return_result}'
        navigate:
          - SUCCESS: id_equals_to_null_recycle
          - FAILURE: on_failure
    - id_equals_to_null:
        do:
          io.cloudslang.base.json.equals:
            - json_input1: '${check_value}'
            - json_input2: '[]'
        publish: []
        navigate:
          - EQUALS: encode_url_recycle
          - NOT_EQUALS: get_accountEnabled
          - FAILURE: on_failure
    - log_user_status_recycle:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[RES-ERR-002] Guest account restoration could not be completed; Guest Email Address: {mail}; The guest account could not be restored because it is already active or no longer available for recovery.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - retrieve_id:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${check_value}'
            - json_path: '$.[0].id'
        publish:
          - user_id: "${return_result.strip('\"')}"
        navigate:
          - SUCCESS: restore_user
          - FAILURE: on_failure
    - restore_user:
        do:
          io.cloudslang.base.http.http_client_post:
            - url: "${graph_base_url + '/directory/deletedItems/' + user_id + '/restore'}"
            - headers: "${'Authorization: Bearer ' + auth_token}"
            - body: '{}'
            - content_type: application/json
        navigate:
          - SUCCESS: convert_epoc
          - FAILURE: http_error
    - convert_epoc:
        do:
          bv.scripts.convert_epoc:
            - epocDateTime: '${expirationDate}'
        publish:
          - expirationDate: '${UTCDateTime}'
        navigate:
          - SUCCESS: sleep
    - sleep:
        do:
          io.cloudslang.base.utils.sleep:
            - seconds: '5'
        navigate:
          - SUCCESS: update_user_recycle
          - FAILURE: on_failure
    - update_user_recycle:
        do:
          io.cloudslang.base.http.http_client_patch:
            - url: "${graph_base_url + '/users/' + user_id.strip('\"')}"
            - headers: "${'Authorization: Bearer ' + auth_token.strip('[]\"')}"
            - body: "${\"{\"+(f'\"employeeLeaveDateTime\":\"{expirationDate}\"')+(f',\"otherMails\":[\"{requesterEmail}\"]' if requesterEmail else '') +\"}\"}"
            - content_type: application/json
            - userId: '${userId}'
        publish:
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: update_user_success
          - FAILURE: http_error
    - update_user_success:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
            - expirationDate: '${expirationDate}'
        publish:
          - status: Success
          - log: "${f'Guest account restoration completed successfully; Guest Email Address: {mail}; Expiration Date: {cs_substring((expirationDate if expirationDate else \"\"),0,10)}; The guest account has been successfully restored  and the account expiration date has been updated as requested.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - update_user:
        do:
          io.cloudslang.base.http.http_client_patch:
            - url: "${graph_base_url + '/users/' + user_id.strip('\"')}"
            - headers: "${'Authorization: Bearer ' + auth_token.strip('[]\"')}"
            - body: "${\"{\"+(f'\"accountEnabled\":true, \"otherMails\":[], \"employeeLeaveDateTime\":\"{expirationDate}\"')+\"}\"}"
            - content_type: application/json
            - userId: '${userId}'
        publish:
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: update_user_othermails
          - FAILURE: http_error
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
    - FAILURE
    - SUCCESS
extensions:
  graph:
    steps:
      update_user:
        x: 840
        'y': 960
      start:
        x: 120
        'y': 80
      retrieve_value_recycle:
        x: 1240
        'y': 520
      id_equals_to_null_recycle:
        x: 1240
        'y': 720
      is_true:
        x: 840
        'y': 520
      update_user_success:
        x: 1560
        'y': 720
        navigate:
          03ba7aa2-9b66-3c9c-c0f3-3cc35750f4a3:
            targetId: b0d521db-1dc6-426c-1a6b-26a6d33fcc64
            port: SUCCESS
      encode_url:
        x: 480
        'y': 80
      update_user_othermails:
        x: 1160
        'y': 960
      get_auth_token:
        x: 280
        'y': 80
      log_user_status:
        x: 1040
        'y': 520
        navigate:
          cae4c1e7-d8f2-2db9-440b-6fb15cf120da:
            targetId: b0d521db-1dc6-426c-1a6b-26a6d33fcc64
            port: SUCCESS
      convert_epoc:
        x: 1400
        'y': 320
      retrieve_value:
        x: 840
        'y': 80
      id_equals_to_null:
        x: 1040
        'y': 80
      http_error:
        x: 480
        'y': 320
        navigate:
          11a1d7f7-1d7b-faf3-7367-e76d86e78a6f:
            targetId: 386c4d97-6a3a-a585-122c-f3203991eb99
            port: SUCCESS
          71718d60-5c22-1b64-c52c-bacdb5dea41c:
            targetId: 729ccb9b-bd2c-2c46-3e1d-4c847b2f3ff6
            port: FAILURE
      get_user_by_email_recycle:
        x: 1240
        'y': 320
      update_user_recycle:
        x: 1560
        'y': 80
      sleep:
        x: 1400
        'y': 80
      encode_url_recycle:
        x: 1240
        'y': 80
      restore_user:
        x: 1400
        'y': 520
      get_accountEnabled:
        x: 1040
        'y': 240
      retrieve_id:
        x: 1400
        'y': 720
      log_user_status_recycle:
        x: 1040
        'y': 720
        navigate:
          e8ed558e-2600-bf88-0ea6-7cc9ba9e8216:
            targetId: b0d521db-1dc6-426c-1a6b-26a6d33fcc64
            port: SUCCESS
      get_user_by_email:
        x: 680
        'y': 80
    results:
      FAILURE:
        729ccb9b-bd2c-2c46-3e1d-4c847b2f3ff6:
          x: 280
          'y': 320
      SUCCESS:
        b0d521db-1dc6-426c-1a6b-26a6d33fcc64:
          x: 1560
          'y': 960
        386c4d97-6a3a-a585-122c-f3203991eb99:
          x: 480
          'y': 520
