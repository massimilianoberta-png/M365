namespace: bv.scripts
operation:
  name: messages_map
  inputs:
    - http_error
  python_action:
    use_jython: false
    script: |-
      # do not remove the execute function
      import re

      ERROR_MAP = [
          ("The invited user already exists in the directory as object ID",   "No new guest account was created as the account already exists in the directory. Please refer to the account information above for the current account and invitation status."),
          ("This user cannot be invited because the domain of the user's email address is a verified domain of this directory",   "The provided guest email address belongs to an internal user (Eg: xx.yy@bureauveritas.com) within the BV organization. Internal email addresses cannot be created as guest account. Please submit the request using an external email address."),
          ("Group email address is not supported",    "The provided guest email address is a group email address. Guest accounts can only be created using individual email addresses. Please provide a valid individual email address and submit a new request."),
      ]

      def execute(http_error):
          # code goes here
          # you can add additional helper methods below.
          for keyword, friendly_message in ERROR_MAP:
              if keyword.lower() in http_error.lower():
                  return {"http_result": friendly_message}
          return {"http_result": http_error}
  outputs:
    - http_result
  results:
    - SUCCESS
