namespace: bv.scripts
operation:
  name: convert_epoc
  inputs:
    - epocDateTime
  python_action:
    use_jython: false
    script: "from datetime import datetime, timezone\r\n\r\ndef execute(epocDateTime):\r\n    if epocDateTime is None:\r\n        return {\"UTCDateTime\": None}\r\n    \r\n    epoch_time = float(epocDateTime)\r\n    # if epoch is in milliseconds (>10 digits), converts into seconds\r\n    if epoch_time > 9_999_999_999:\r\n        epoch_time = epoch_time / 1000\r\n    utc_time = datetime.fromtimestamp(epoch_time, tz=timezone.utc).strftime(\"%Y-%m-%dT%H:%M:%SZ\")\r\n    return {\"UTCDateTime\": utc_time}"
  outputs:
    - UTCDateTime
  results:
    - SUCCESS
