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

  test "mcp mode renders shared markup with skip on root and menu" do
    get "/mcp-add-to-list"

    assert_response :success
    assert_includes response.body, "stylesheet"
    refute_includes response.body, "Secret Shelf"
    refute_includes response.body, @page.id
    refute_includes response.body, "<details"

    roots = css_select("[data-controller='recording-studio-lists--add-to-list']")
    assert_equal 4, roots.size
    menu_ids = roots.map { |root| root["data-recording-studio-lists--add-to-list-menu-id-value"] }
    assert_equal menu_ids, menu_ids.uniq
    roots.each do |root|
      assert_equal "true", root["data-recording-studio-lists--add-to-list-mcp-value"]
      assert_equal "$record.id", root["data-recording-studio-lists--add-to-list-recording-id-value"]
      menu_id = root["data-recording-studio-lists--add-to-list-menu-id-value"]
      assert_match(/\Aadd-to-list-menu-\d+\z/, menu_id)
      assert root.key?("data-mcp-skip")
      trigger = root.at_css("button.fp-hit-target")
      refute trigger.key?("data-mcp-skip")
      assert_includes trigger["data-action"].to_s, "click->flat-pack--button-dropdown#toggle"
      menu = root.at_css("[data-recording-studio-lists--add-to-list-target='menu']")
      assert_equal menu_id, menu["id"]
      assert menu.key?("data-mcp-skip")
      reveal = root.at_css("[data-recording-studio-lists--add-to-list-target='reveal']")
      assert_equal "button", reveal.name
      assert_nil reveal["href"]
      assert root.at_css("[data-recording-studio-lists--add-to-list-target='row']")
      assert root.at_css("[data-recording-studio-lists--add-to-list-target='locked']")
      assert root.at_css("[data-recording-studio-lists--add-to-list-target='create']")
    end

    mcp_names = Nokogiri::HTML(response.body).xpath("//@*[starts-with(name(), 'data-mcp-')]").map(&:name).uniq
    assert_equal %w[data-mcp-skip], mcp_names
  end

  test "mcp preview rows use shared checks and a disabled view-only row" do
    get "/mcp-add-to-list"

    assert_response :success
    out = section("add-to-list-out")
    inside = section("add-to-list-in")
    menu = section("add-to-list-menu")
    empty = section("add-to-list-empty")

    refute_nil heart(out)
    refute_nil heart(inside)
    assert_heart_state(heart(out), pressed: false)
    assert_heart_state(heart(inside), pressed: true)

    saved = list_button(menu, "Launch coverage")
    quiet = list_button(menu, "Quiet shelf")
    locked = list_button(menu, "View only")

    assert_row_check(saved, pressed: true)
    assert_row_check(quiet, pressed: false)
    assert locked["disabled"]
    assert_includes locked["class"], "opacity-50"
    assert_includes locked["class"], "cursor-not-allowed"
    assert_nil locked["form"]

    empty_state = empty.at_css("[data-recording-studio-lists--add-to-list-target='empty']")
    loading_state = empty.at_css("[data-recording-studio-lists--add-to-list-target='loading']")
    assert_includes empty.text, "No lists yet."
    assert_includes empty.text, "Looking for lists…"
    assert empty_state.key?("hidden")
    assert_nil loading_state["hidden"]
    assert section("add-to-list-in").at_css("[data-recording-studio-lists--add-to-list-target='empty']")["hidden"]
    assert section("add-to-list-in").at_css("[data-recording-studio-lists--add-to-list-target='loading']")["hidden"]
  end

  test "web mode output has no mcp attributes" do
    get "/"

    assert_response :success
    refute_includes response.body, "Secret Shelf"
    assert_select "[data-controller='recording-studio-lists--add-to-list']"
    assert_select "turbo-frame[id^='add-to-list-menu-frame-'][loading=lazy]"
    refute_includes response.body, "data-mcp-skip"
    refute_includes response.body, "data-mcp-load"
    refute_includes response.body, "data-mcp-call"
    refute_includes response.body, "data-mcp-pressed"
    refute_includes response.body, "$record.id"
    refute_includes response.body, "<details"
    css_select("[data-controller='recording-studio-lists--add-to-list']").each do |root|
      assert_equal "false", root["data-recording-studio-lists--add-to-list-mcp-value"]
      assert_equal @page.id, root["data-recording-studio-lists--add-to-list-recording-id-value"]
    end

    frame = css_select("turbo-frame[id^='add-to-list-menu-frame-']").first
    get frame["src"], headers: { "Turbo-Frame" => frame["id"] }
    assert_response :success
    assert_includes response.body, "Secret Shelf"
    assert_select "form[action='/lists/#{@shelf.id}/items']"
  end

  test "mcp preview stub gives not-in-a-list its own record with no membership" do
    source = Rails.root.join("app/javascript/mcp_add_to_list_preview.js").read

    assert_includes source, '"add-to-list-out": RECORD_OUT'
    assert_includes source, "[RECORD_OUT]: empty ? [] : lists(false)"
    assert_includes source, "[RECORD_IN]: empty ? [] : lists(true)"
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
    assert_includes html, 'data-recording-studio-lists--add-to-list-mcp-value="true"'
    assert_includes html, 'data-recording-studio-lists--add-to-list-recording-id-value="$record.id"'
    refute_includes html, "Secret Shelf"
    refute_includes html, @page.id

    error = assert_raises(ArgumentError) do
      view.recording_studio_add_to_list(mode: :mcp, rows: "Launch coverage")
    end
    assert_match(/rows/, error.message)

    kept = Nokogiri::HTML(view.recording_studio_add_to_list(
                            mode: :mcp,
                            icon: "heart",
                            icon_only: true,
                            round: true,
                            rows: [{ name: "Launch coverage", contains: true }]
                          ))
    member = kept.css("button").find { |button| button.text.include?("Launch coverage") }
    assert_row_check(member, pressed: true)
    refute member["disabled"]

    solid = view.recording_studio_add_to_list(
      mode: :mcp,
      icon: "heart",
      icon_only: true,
      icon_variant: :solid,
      rows: [{ name: "Launch coverage", contains: false }]
    )
    solid_heart = Nokogiri::HTML(solid).at_css("button.fp-hit-target")
    assert_equal 1, solid_heart.css("svg").size
    refute_includes solid_heart.to_html, 'fill="none"'

    plain = Nokogiri::HTML(view.recording_studio_add_to_list(mode: :mcp))
    assert plain.at_css("[data-mcp-skip]")
    assert_nil plain.at_css("[data-mcp-pressed-any]")
    empty = plain.at_css("[data-recording-studio-lists--add-to-list-target='empty']")
    loading = plain.at_css("[data-recording-studio-lists--add-to-list-target='loading']")
    assert_includes empty.text, "No lists yet."
    assert empty.key?("hidden")
    assert_includes loading.text, "Looking for lists…"
    assert_nil loading["hidden"]
  end

  private

  def assert_heart_state(button, pressed:)
    outline = button.at_css("svg[data-recording-studio-lists-trigger='outline']")
    solid = button.at_css("svg[data-recording-studio-lists-trigger='solid']")
    assert_equal 2, button.css("svg.fp-button-icon").size
    assert_equal pressed.to_s, button["aria-pressed"]
    if pressed
      assert outline.key?("hidden")
      assert_nil solid["hidden"]
    else
      assert_nil outline["hidden"]
      assert solid.key?("hidden")
    end
  end

  def assert_row_check(button, pressed:)
    check = button.at_css("svg")
    assert_includes check.to_html, 'data-recording-studio-lists--add-to-list-target="check"'
    if pressed
      assert_nil check["hidden"]
    else
      assert check.key?("hidden")
    end
  end

  def section(id)
    css_select("##{id}").first
  end

  def heart(section)
    section.at_css("button.fp-hit-target")
  end

  def list_button(section, name)
    section.css("button").find { |button| button.text.include?(name) }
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
