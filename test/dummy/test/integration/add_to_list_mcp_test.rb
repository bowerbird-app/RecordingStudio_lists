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
    regions = loaded.map { |node| node["data-mcp-region"] }
    assert_equal regions.uniq, regions
    loaded.each do |node|
      assert_includes node["class"].to_s, "fp-button-dropdown__menu"
      assert_equal tool("list_lists"), node["data-mcp-load"]
      assert_nil node["data-mcp-result"]
      assert_nil node["data-mcp-call-when"]
      assert_match(/\A[A-Za-z][A-Za-z0-9_-]*\z/, node["data-mcp-region"])
      assert_equal({ "recording_id" => "$record.id" }, JSON.parse(node["data-mcp-args"]))
      assert node.at_css("template[data-mcp-list-field='records']")
      details = node.at_css("details")
      refute details["open"]
      summary = details.at_css("summary")
      assert_includes summary.text, "List"
      assert summary.at_css("svg")
      assert details.at_css("form[data-mcp-form]")
      assert_equal details, details.at_css("form[data-mcp-form]").parent
    end
    refute_includes response.body, "data-mcp-then"
    refute_includes response.body, "data-mcp-args-field"
    refute_includes response.body, "data-mcp-pressed-field"
    refute_includes response.body, "$record.root_id"
  end

  test "pressed follows contains and tool names come from the public list" do
    get "/mcp-add-to-list"

    assert_response :success
    out = section("add-to-list-out")
    inside = section("add-to-list-in")
    menu = section("add-to-list-menu")
    empty = section("add-to-list-empty")

    assert_heart(out, pressed: false)
    assert_heart(inside, pressed: true)
    assert_heart(menu, pressed: true)
    assert_heart(empty, pressed: false)
    assert_equal "false", list_button(out, "Launch coverage")["data-mcp-pressed"]
    assert_equal "false", list_button(out, "Launch coverage")["aria-pressed"]
    assert_equal "contains", list_button(out, "Launch coverage")["data-mcp-pressed-path"]
    assert_equal "true", list_button(inside, "Launch coverage")["aria-pressed"]

    saved = list_button(menu, "Launch coverage")
    quiet = list_button(menu, "Quiet shelf")
    locked = list_button(menu, "View only")

    [saved, quiet].each { |button| assert_member_call(button, menu) }
    assert_equal "true", saved["data-mcp-pressed"]
    assert_equal "false", quiet["data-mcp-pressed"]
    assert_nil locked["data-mcp-call"]
    assert_nil locked["data-mcp-call-pressed"]
    assert_nil locked["data-mcp-args"]
    assert_nil locked["data-mcp-args-pressed"]
    assert_nil locked["data-mcp-refresh"]
    assert locked["disabled"]

    template = menu.at_css("template")
    assert_equal "records", template["data-mcp-list-field"]
    assert_member_call(template.at_css("[data-mcp-call]"), menu)
    assert_includes template.at_css("span").to_html, 'data-mcp-text="name"'
    assert_row_check(saved, pressed: true)
    assert_row_check(quiet, pressed: false)
    assert_row_check(template.at_css("[data-mcp-call]"), pressed: false)

    assert_create_form(empty)
    assert_create_form(menu)
    assert empty.at_css("[data-mcp-list-empty]")
    assert_includes empty.text, "No lists yet."
    assert_nil empty.at_css("[data-mcp-list-empty]")["hidden"]
    assert section("add-to-list-in").at_css("[data-mcp-list-empty]")["hidden"]
  end

  test "pressed icons stay svg markup when view annotations are on" do
    previous = ActionView::Base.annotate_rendered_view_with_filenames
    ActionView::Base.annotate_rendered_view_with_filenames = true

    get "/mcp-add-to-list"

    assert_response :success
    refute_includes response.body, "Unknown heroicon"
    assert_pressed_icons(heart(section("add-to-list-out")))
    assert_pressed_icons(heart(section("add-to-list-in")))
  ensure
    ActionView::Base.annotate_rendered_view_with_filenames = previous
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
    refute_includes response.body, "data-mcp-call-pressed"
    refute_includes response.body, "data-mcp-refresh"
    refute_includes response.body, "data-mcp-pressed-any"
    refute_includes response.body, "data-mcp-pressed-show"
    refute_includes response.body, "data-mcp-reset-on-success"
    refute_includes response.body, "$record.id"
    refute_includes response.body, "$record.root_id"
    refute_includes response.body, "<details"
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
    kept_heart = kept_html.at_css("button.fp-hit-target")
    assert_equal "true", kept_heart["aria-pressed"]
    assert_equal "true", kept_heart["data-mcp-pressed"]
    assert_pressed_icons(kept_heart)
    member = kept_html.css("button[data-mcp-call]").find { |button| button.text.include?("Launch coverage") }
    assert_equal "true", member["aria-pressed"]
    assert_equal tool("remove_from_list"), member["data-mcp-call-pressed"]
    assert_row_check(member, pressed: true)

    solid = view.recording_studio_add_to_list(
      mode: :mcp,
      icon: "heart",
      icon_only: true,
      icon_variant: :solid,
      rows: [{ name: "Launch coverage", contains: false }]
    )
    solid_heart = Nokogiri::HTML(solid).at_css("button.fp-hit-target")
    assert_nil solid_heart["aria-pressed"]
    assert_pressed_icons(solid_heart)

    plain = Nokogiri::HTML(view.recording_studio_add_to_list(mode: :mcp))
    assert plain.at_css("[data-mcp-pressed-any]")
    assert_nil plain.at_css("button.fp-hit-target [data-mcp-pressed-show]")
    assert_row_check(plain.at_css("template [data-mcp-call]"), pressed: false)
  end

  test "open mcp menu keeps load region template and form together after a body move" do
    get "/mcp-add-to-list"

    assert_response :success
    doc = Nokogiri::HTML(response.body)
    menu = doc.at_css("#add-to-list-menu [data-mcp-load]")
    template = menu.at_css("template[data-mcp-list-field='records']")
    form = menu.at_css("form[data-mcp-form]")
    region = menu["data-mcp-region"]
    heart = doc.at_css("#add-to-list-menu button.fp-hit-target")

    doc.at_css("body").add_child(menu)

    assert_equal "body", menu.parent.name
    assert_equal menu, template.parent
    assert menu.at_css("form[data-mcp-form]")
    assert_equal form["data-mcp-refresh"], region
    assert_equal region, heart["data-mcp-pressed-any"]
    assert_equal region, doc.at_css("body > [data-mcp-region]")["data-mcp-region"]

    clone = template.at_css("[data-mcp-call]").dup
    clone.at_css("[data-mcp-text]").content = "After refresh"
    clone["data-mcp-list-item"] = ""
    clone["data-mcp-pressed"] = "true"
    clone["aria-pressed"] = "true"
    template.add_next_sibling(clone)

    refreshed = menu.css("button[data-mcp-call]").find { |button| button.text.include?("After refresh") }
    assert refreshed
    assert_includes refreshed.ancestors.map(&:name), "body"
    assert_equal region, refreshed["data-mcp-refresh"]
    assert_equal "true", refreshed["data-mcp-pressed"]
    assert_row_check(refreshed, pressed: true)
  end

  private

  def assert_heart(section, pressed:)
    button = heart(section)
    region = section.at_css("[data-mcp-load]")["data-mcp-region"]
    assert_equal region, button["data-mcp-pressed-any"]
    assert_nil button["data-mcp-pressed-path"]
    assert_pressed_icons(button)
    if pressed
      assert_equal "true", button["data-mcp-pressed"]
      assert_equal "true", button["aria-pressed"]
    else
      assert_nil button["data-mcp-pressed"]
      assert_nil button["aria-pressed"]
    end
  end

  def assert_pressed_icons(button)
    icons = button.css("[data-mcp-pressed-show]")
    assert_equal %w[off on], icons.map { |icon| icon["data-mcp-pressed-show"] }
    assert_includes icons[0].to_html, 'fill="none"'
    refute_includes icons[1].to_html, 'fill="none"'
  end

  def assert_row_check(button, pressed:)
    check = button.at_css("svg")
    assert_equal RecordingStudioLists::AddToListMcp::PRESSED_ON, check["data-mcp-pressed-show"]
    assert_nil check["hidden"]
    refute_match(/(?:^|\s)hidden(?:\s|$)/, check["class"].to_s)
    refute_includes check.to_html, 'data-recording-studio-lists--add-to-list-target="check"'
    if pressed
      assert_equal "true", button["data-mcp-pressed"]
    else
      assert_not_equal "true", button["data-mcp-pressed"].to_s
    end
  end

  def assert_member_call(button, section)
    region = section.at_css("[data-mcp-load]")["data-mcp-region"]
    member_args = { "id" => "$item.id", "recording_id" => "$record.id" }
    assert_equal tool("add_to_list"), button["data-mcp-call"]
    assert_equal tool("remove_from_list"), button["data-mcp-call-pressed"]
    assert_equal "contains", button["data-mcp-pressed-path"]
    assert_equal "local", button["data-mcp-result"]
    assert_equal region, button["data-mcp-refresh"]
    assert_nil button["data-mcp-then"]
    assert_equal member_args, JSON.parse(button["data-mcp-args"])
    assert_equal member_args, JSON.parse(button["data-mcp-args-pressed"])
  end

  def assert_create_form(section)
    region = section.at_css("[data-mcp-load]")["data-mcp-region"]
    details = section.at_css("details")
    summary = details.at_css("summary")
    form = details.at_css("form")
    parent = form.at_css("input[name='parent_id']")
    refute details["open"]
    assert_includes summary.text, "List"
    assert summary.at_css("svg")
    refute summary["data-mcp-form"]
    assert_equal details, form.parent
    assert_equal tool("create_list"), form["data-mcp-form"]
    assert details.at_css("form[data-mcp-reset-on-success]")
    assert_equal "local", form["data-mcp-result"]
    assert_equal region, form["data-mcp-refresh"]
    assert_nil form["data-mcp-args"]
    assert_nil form["data-mcp-then"]
    assert_equal "name", form.at_css("input[name='name']")["data-mcp-field"]
    assert_nil parent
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
