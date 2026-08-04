namespace: bv.scripts
operation:
  name: days_diff
  inputs:
    - date
  python_action:
    use_jython: false
    script: |-
      # do not remove the execute function
      from datetime import datetime, timezone
      def execute(date):
          input_date = datetime.fromisoformat(date.replace("Z", "+00:00"))
          days = (datetime.now(timezone.utc) - input_date).days
          return {"days":days}
  outputs:
    - days
  results:
    - SUCCESS
