namespace: bv.o365
properties:
  - grant_type: client_credentials
  - client_id:
      value: ''
      sensitive: true
  - client_secret:
      value: ''
      sensitive: true
  - scope: 'https://graph.microsoft.com/.default'
  - tenant_id: ''
  - graph_base_url: 'https://graph.microsoft.com/v1.0'
