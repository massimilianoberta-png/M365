namespace: bv.scripts
operation:
  name: encode_body
  inputs:
    - grant_type: "${get_sp('bv.o365.grant_type')}"
    - client_id:
        sensitive: true
        default: "${get_sp('bv.o365.client_id')}"
    - client_secret:
        sensitive: true
        default: "${get_sp('bv.o365.client_secret')}"
    - scope: "${get_sp('bv.o365.scope')}"
  python_action:
    use_jython: false
    script: |-
      # do not remove the execute function
      from urllib.parse import urlencode
      def execute(grant_type, client_id, client_secret, scope):
          # code goes here
          params = {
              "grant_type":    grant_type,
              "client_id":     client_id,
              "client_secret": client_secret,
              "scope":         scope
          }
          return {"body": urlencode(params)}
      # you can add additional helper methods below.
  outputs:
    - body
  results:
    - SUCCESS
