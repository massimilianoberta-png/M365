namespace: bv.o365.guest
flow:
  name: get_auth_token
  inputs:
    - client_id: "${get_sp('bv.o365.client_id')}"
    - client_secret: "${get_sp('bv.o365.client_secret')}"
    - grant_type: "${get_sp('bv.o365.grant_type')}"
    - tenant_id: "${get_sp('bv.o365.tenant_id')}"
    - graph_base_url: "${get_sp('bv.o365.graph_base_url')}"
    - scope: "${get_sp('bv.o365.scope')}"
  workflow:
    - encode_body:
        do:
          bv.scripts.encode_body: []
        publish:
          - body
        navigate:
          - SUCCESS: get_auth_token
    - get_auth_token:
        do:
          io.cloudslang.base.http.http_client_post:
            - url: "${'https://login.microsoftonline.com/'+get_sp('bv.o365.tenant_id')+'/oauth2/v2.0/token'}"
            - body: '${body}'
            - content_type: application/x-www-form-urlencoded
        publish:
          - token_result: '${return_result}'
        navigate:
          - SUCCESS: token
          - FAILURE: get_token_failed
    - get_token_failed:
        do:
          io.cloudslang.base.utils.do_nothing:
            - token_result: '${token_result}'
        publish:
          - status: Failed
          - log: "${'[AUT-TKN-001] ' + token_result}"
          - token_result
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: FAILURE
    - token:
        do:
          io.cloudslang.base.utils.do_nothing:
            - token_result: '${token_result}'
        publish:
          - auth_token: "${(cs_json_query(token_result,'$.access_token')).strip('[]\"')}"
          - token_result: '${None}'
        navigate:
          - SUCCESS: SUCCESS
          - FAILURE: on_failure
  outputs:
    - auth_token: '${auth_token}'
    - token_result: '${token_result}'
  results:
    - SUCCESS
    - FAILURE
extensions:
  graph:
    steps:
      encode_body:
        x: 240
        'y': 80
      get_auth_token:
        x: 440
        'y': 80
      get_token_failed:
        x: 440
        'y': 280
        navigate:
          0a87922a-4bab-d6ec-f424-cbdeb2ccff3d:
            targetId: 62c81185-7744-5e77-e12e-f6231986b183
            port: SUCCESS
          85d52fcb-e5b4-2b43-09db-0a0bd4b09cc9:
            targetId: 188cfa0b-3cd8-4609-a8e0-02f287c27272
            port: FAILURE
      token:
        x: 640
        'y': 80
        navigate:
          9c14df96-0440-4bf0-2d29-659e78098f80:
            targetId: 62c81185-7744-5e77-e12e-f6231986b183
            port: SUCCESS
    results:
      SUCCESS:
        62c81185-7744-5e77-e12e-f6231986b183:
          x: 840
          'y': 80
      FAILURE:
        188cfa0b-3cd8-4609-a8e0-02f287c27272:
          x: 840
          'y': 280
