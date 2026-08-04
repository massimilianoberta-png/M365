namespace: bv.o365.guest
flow:
  name: delete_soft
  inputs:
    - graph_base_url:
        default: "${get_sp('bv.o365.graph_base_url')}"
        private: true
        required: true
    - mail
    - requesterEmail:
        required: false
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
            - url: "${\"$filter=userType eq 'Guest' and mail eq '\" + mail + \"'&$select=id,displayName,mail,userPrincipalName,userType,accountEnabled,createdDateTime,externalUserState,userType\"}"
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
    - log_user_status:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[DEL-ERR-001] Guest account deletion could not be completed; Guest Email Address: {mail}; No guest account was found for the provided email address in Microsoft Entra ID. The account may have already been deleted or the submitted email address may be incorrect or does not belong to guest account. Please verify the email address and submit a new request if required.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - retrieve_id:
        do:
          io.cloudslang.base.json.json_path_query:
            - json_object: '${check_value}'
            - json_path: '$[0].id'
        publish:
          - user_id: "${return_result.strip('\"')}"
        navigate:
          - SUCCESS: delete_user
          - FAILURE: on_failure
    - delete_user:
        do:
          io.cloudslang.base.http.http_client_delete:
            - url: "${graph_base_url + '/users/' + user_id}"
            - headers: "${'Authorization: Bearer ' + auth_token}"
            - content_type: application/json
        publish:
          - http_result: '${return_result}'
        navigate:
          - SUCCESS: delete_user_success
          - FAILURE: http_error
    - delete_user_success:
        do:
          io.cloudslang.base.utils.do_nothing:
            - mail: '${mail}'
        publish:
          - status: Success
          - log: "${f'Guest account deletion completed successfully; Guest Email Address: {mail}; The guest account has been removed successfully. The user no longer has access to organizational resources through this guest account.'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
    - http_error:
        do:
          io.cloudslang.base.utils.do_nothing:
            - http_result: "${(cs_json_query(http_result,'$.error.message')).strip('[]\"')}"
            - mail: '${mail}'
        publish:
          - status: Failed
          - log: "${f'[DEL-HTTP-001] Guest account deletion could not be completed; Guest Email Address: {mail}; Reason: {http_result}'}"
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: FAILURE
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
      start:
        x: 160
        'y': 120
      delete_user_success:
        x: 800
        'y': 600
        navigate:
          12060216-51e2-9b21-1306-5c0c40253c8b:
            targetId: 45aa865a-566d-ddc7-ee30-5c183d02b41a
            port: SUCCESS
      encode_url:
        x: 480
        'y': 120
      get_auth_token:
        x: 320
        'y': 120
      log_user_status:
        x: 960
        'y': 440
        navigate:
          9ad4f060-300e-bf2f-a797-0646cf7ad06f:
            targetId: 45aa865a-566d-ddc7-ee30-5c183d02b41a
            port: SUCCESS
      retrieve_value:
        x: 880
        'y': 120
      id_equals_to_null:
        x: 880
        'y': 280
      http_error:
        x: 320
        'y': 280
        navigate:
          f0ca063a-9fe6-71f0-7cf3-49f4e7c8553e:
            targetId: 1079172b-b0c9-077b-684c-8b587349f9f7
            port: SUCCESS
          456bb4f5-9e39-6217-c766-663483b9bedb:
            targetId: d8924d88-a06c-f1d3-e056-d7d17aae5fc3
            port: FAILURE
      retrieve_id:
        x: 800
        'y': 440
      delete_user:
        x: 480
        'y': 600
      get_user_by_email:
        x: 640
        'y': 120
    results:
      FAILURE:
        d8924d88-a06c-f1d3-e056-d7d17aae5fc3:
          x: 160
          'y': 280
      SUCCESS:
        45aa865a-566d-ddc7-ee30-5c183d02b41a:
          x: 960
          'y': 600
        1079172b-b0c9-077b-684c-8b587349f9f7:
          x: 320
          'y': 520
