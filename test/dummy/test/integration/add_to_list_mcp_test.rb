# frozen_string_literal: true

require "test_helper"

class AddToListMcpTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "lists-mcp-ui-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
    @root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "MCP lists #{SecureRandom.hex(4)}"),
      actor: @user
    )
    grant_owner_access!(actor: @user, recording: @root)
    @page = RecordingStudio.record!(
      action: "created",
      recordable: Page.new(title: "Press kit #{SecureRandom.hex(4)}"),
      root_recording: @root,
      parent_recording: @root,
      actor: @user
    ).recording
    @shelf = RecordingStudio::Lists.create(parent: @root, name: "Secret Shelf", actor: @user)
    sign_in @user
    select_root(@root)
  end

  test "mcp mode renders with no recording and does not load lists" do
    get "/mcp-add-to-list"

    assert_response :success
    assert_includes response.body, "stylesheet"
    refute_includes response.body, "Secret Shelf"
    refute_includes response.body, @page.id

    loaded = css_select("[data-mcp-load]")
    assert_equal 4, loaded.size
    loaded.each do |node|
      assert_equal tool("list_lists"), node["data-mcp-load"]
      assert_nil node["data-mcp-result"]
      assert_nil node["data-mcp-call-when"]
      assert_equal({ "recording_id" => "$record.id" }, JSON.parse(node["data-mcp-args"]))
    end
    refute_includes response.body, "data-mcp-then"
    refute_includes response.body, "data-mcp-args-field"
    refute_includes response.body, "data-mcp-call-pressed"
    refute_includes response.body, "data-mcp-pressed-field"
  end

  test "pressed follows contains and tool names come from the public list" do
    get "/mcp-add-to-list"

    assert_response :success
    out = section("add-to-list-out")
    inside = section("add-to-list-in")
    menu = section("add-to-list-menu")
    empty = section("add-to-list-empty")

    assert_nil heart(out)["aria-pressed"]
    assert_nil heart(out)["data-mcp-pressed"]
    assert_nil heart(inside)["aria-pressed"]
    assert_nil heart(inside)["data-mcp-pressed-path"]
    assert_includes heart(out).at_css("svg").to_html, 'fill="none"'
    assert_includes heart(inside).at_css("svg").to_html, 'fill="none"'
    assert_equal "false", list_button(out, "Launch coverage")["data-mcp-pressed"]
    assert_equal "false", list_button(out, "Launch coverage")["aria-pressed"]
    assert_equal "contains", list_button(out, "Launch coverage")["data-mcp-pressed-path"]
    assert_equal "true", list_button(inside, "Launch coverage")["aria-pressed"]

    saved = list_button(menu, "Launch coverage")
    quiet = list_button(menu, "Quiet shelf")
    locked = list_button(menu, "View only")

    [saved, quiet].each do |button|
      assert_equal tool("add_to_list"), button["data-mcp-call"]
      assert_nil button["data-mcp-call-pressed"]
      assert_equal "contains", button["data-mcp-pressed-path"]
      assert_equal "local", button["data-mcp-result"]
      assert_nil button["data-mcp-then"]
      assert_equal({ "id" => "$item.id", "recording_id" => "$record.id" }, JSON.parse(button["data-mcp-args"]))
    end
    assert_equal "true", saved["data-mcp-pressed"]
    assert_equal "false", quiet["data-mcp-pressed"]
    assert_nil locked["data-mcp-call"]
    assert_nil locked["data-mcp-call-pressed"]
    assert locked["disabled"]

    template = menu.at_css("template")
    assert_equal "records", template["data-mcp-list-field"]
    template_button = template.at_css("[data-mcp-call]")
    assert_equal tool("add_to_list"), template_button["data-mcp-call"]
    assert_nil template_button["data-mcp-call-pressed"]
    assert_equal "contains", template_button["data-mcp-pressed-path"]
    assert_equal "local", template_button["data-mcp-result"]
    assert_includes template.at_css("span").to_html, 'data-mcp-text="name"'

    form = empty.at_css("form")
    assert_equal tool("create_list"), form["data-mcp-form"]
    assert_nil form["data-mcp-result"]
    assert_nil form["data-mcp-args"]
    assert_nil form["data-mcp-then"]
    assert_equal "name", form.at_css("input[name='name']")["data-mcp-field"]
    assert empty.at_css("[data-mcp-list-empty]")
    assert_includes empty.text, "No lists yet."
    assert_nil empty.at_css("[data-mcp-list-empty]")["hidden"]
    assert section("add-to-list-in").at_css("[data-mcp-list-empty]")["hidden"]
  end

  test "web mode output has no mcp attributes" do
    get "/"

    assert_response :success
    assert_includes response.body, "Secret Shelf"
    assert_select "[data-controller='recording-studio-lists--add-to-list']"
    assert_select "form[action='/lists/#{@shelf.id}/items']"
    refute_includes response.body, "data-mcp-load"
    refute_includes response.body, "data-mcp-call"
    refute_includes response.body, "data-mcp-pressed"
    refute_includes response.body, "$record.id"
  end

  test "mcp mode rejects a bad contains value and an unknown mode" do
    get "/mcp-add-to-list"
    view = @controller.view_context

    error = assert_raises(ArgumentError) do
      view.recording_studio_add_to_list(mode: :mcp, rows: [{ name: "Nope", contains: "yes" }])
    end
    assert_match(/contains/, error.message)

    error = assert_raises(ArgumentError) do
      view.recording_studio_add_to_list(@page, mode: :widget)
    end
    assert_match(/mode/, error.message)

    html = view.recording_studio_add_to_list(@page, mode: :mcp, icon: "heart", icon_only: true, round: true)
    assert_includes html, %(data-mcp-load="#{tool("list_lists")}")
    refute_includes html, "Secret Shelf"
    refute_includes html, @page.id

    error = assert_raises(ArgumentError) do
      view.recording_studio_add_to_list(mode: :mcp, rows: "Launch coverage")
    end
    assert_match(/rows/, error.message)

    kept = view.recording_studio_add_to_list(
      mode: :mcp,
      icon: "heart",
      icon_only: true,
      round: true,
      rows: [{ name: "Launch coverage", contains: true }]
    )
    kept_html = Nokogiri::HTML(kept)
    assert_nil kept_html.at_css("button.fp-hit-target")["aria-pressed"]
    assert_includes kept_html.at_css("button.fp-hit-target svg").to_html, 'fill="none"'
    member = kept_html.css("button[data-mcp-call]").find { |button| button.text.include?("Launch coverage") }
    assert_equal "true", member["aria-pressed"]

    solid = view.recording_studio_add_to_list(
      mode: :mcp,
      icon: "heart",
      icon_only: true,
      icon_variant: :solid,
      rows: [{ name: "Launch coverage", contains: false }]
    )
    refute_includes Nokogiri::HTML(solid).at_css("button.fp-hit-target svg").to_html, 'fill="none"'
  end

  private

  def section(id)
    css_select("##{id}").first
  end

  def heart(section)
    section.at_css("button.fp-hit-target")
  end

  def list_button(section, name)
    section.css("button").find { |button| button.text.include?(name) }
  end

  def tool(name)
    found = RecordingStudioLists::McpCopy::PUBLIC_TOOL_NAMES.find { |entry| entry == name }
    assert found, name
    found
  end

  def grant_owner_access!(actor:, recording:)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  end

  def select_root(root)
    patch "/recording_studio_root_switchable/v1/root_switch", params: {
      scope: "all_workspaces",
      root_switch: { root_recording_id: root.id, return_to: "/" }
    }
    follow_redirect!
  end
end
