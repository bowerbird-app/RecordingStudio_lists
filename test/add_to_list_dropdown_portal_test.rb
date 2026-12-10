# frozen_string_literal: true

require "open3"

require_relative "test_helper"

class AddToListDropdownPortalTest < Minitest::Test
  SCRIPT = File.expand_path("javascript/add_to_list_dropdown_portal.js", __dir__)
  CONTROLLER = File.expand_path(
    "../app/javascript/recording_studio_lists/controllers/add_to_list_controller.js",
    __dir__
  )

  def test_two_cards_each_open_their_own_menu_through_real_flatpack
    flatpack = Gem.loaded_specs.fetch("flat_pack").full_gem_path
    mcp_ui = Gem.loaded_specs.fetch("recording_studio_mcp_ui").full_gem_path
    output, status = Open3.capture2e(
      {
        "FLATPACK_ROOT" => flatpack,
        "ADD_TO_LIST_CONTROLLER" => CONTROLLER,
        "MCP_UI_BOOT" => File.join(mcp_ui, "app/javascript/recording_studio_mcp_ui/boot.js")
      },
      "node",
      SCRIPT
    )

    assert status.success?, output
    assert_equal "ok", output.strip
  end
end
