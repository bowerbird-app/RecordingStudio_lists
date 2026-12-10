# frozen_string_literal: true

module RecordingStudioLists
  module McpUi
    IDENTIFIER = "recording-studio-lists--add-to-list"
    CONTROLLER = "app/javascript/recording_studio_lists/controllers/add_to_list_controller.js"

    module_function

    def register!
      return unless defined?(::RecordingStudio::MCP_UI)

      RecordingStudio::MCP_UI.register_controller(
        IDENTIFIER,
        path: Engine.root.join(CONTROLLER)
      )
    end
  end
end
