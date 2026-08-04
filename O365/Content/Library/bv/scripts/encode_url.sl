namespace: bv.scripts
operation:
  name: encode_url
  inputs:
    - url
  python_action:
    use_jython: false
    script: |-
      # do not remove the execute function
      from urllib.parse import quote_plus
      def execute(url):
          params = url
          return {"url_encoded": quote_plus(params,safe="@.,&=")}
      # you can add additional helper methods below.
  outputs:
    - url_encoded
  results:
    - SUCCESS
