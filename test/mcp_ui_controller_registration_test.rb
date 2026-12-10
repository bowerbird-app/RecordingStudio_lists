# frozen_string_literal: true

require "test_helper"
require "recording_studio_mcp_ui"

class McpUiControllerRegistrationTest < Minitest::Test
  IDENTIFIER = "recording-studio-lists--add-to-list"

  def setup
    RecordingStudio::MCP_UI.reset_controller_registry!
  end

  def teardown
    RecordingStudio::MCP_UI.reset_controller_registry!
  end

  def test_registers_add_to_list_controller_with_the_controller_file
    RecordingStudioLists::McpUi.register!

    registration = RecordingStudio::MCP_UI.find_controller(IDENTIFIER)
    expected = RecordingStudioLists::Engine.root.join(
      "app/javascript/recording_studio_lists/controllers/add_to_list_controller.js"
    )

    assert_equal IDENTIFIER, registration.identifier
    assert_equal File.realpath(expected), registration.path
    assert File.file?(registration.path)
  end
end
