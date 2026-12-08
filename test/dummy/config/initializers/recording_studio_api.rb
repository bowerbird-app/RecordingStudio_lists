# frozen_string_literal: true

return unless defined?(RecordingStudioApi)

RecordingStudioApi.configure do |config|
  config.rate_limit_oauth_enabled = false
  config.rate_limit_api_pre_auth_enabled = false
  config.rate_limit_api_enabled = false
  config.rate_limit_fail_closed = false
  # Public keys belong to workspace roots. Operations is a separate API.
  # recording_studio_api 1.26 binds each API to one root type.
  config.root_type = "Workspace"
  config.api :operations do |api|
    api.root_type = "AdminRoot"
  end
  # No admin root model in this dummy. Default ["AdminRoot"] would make AdminApi
  # declare an unregistered parent when CI eager-loads the model.
  config.admin_root_recordable_type_names = []
end
