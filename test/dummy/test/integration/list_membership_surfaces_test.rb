# frozen_string_literal: true

require "test_helper"

class ListMembershipSurfacesTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "lists-surfaces-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
    @root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "Lists surfaces #{SecureRandom.hex(4)}"),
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
    @holding = RecordingStudio::Lists.create(parent: @root, name: "Holding", actor: @user)
    @shelf = RecordingStudio::Lists.create(parent: @root, name: "Shelf", actor: @user)
    @token = issue_token
    sign_in @user
    select_root(@root)
  end

  test "add_to_list via the API persists and list_lists contains matches the web list" do
    post "/recording_studio_api/api/v1/lists/#{@holding.id}/actions/list_add",
         headers: json_headers,
         params: { recording_id: @page.id },
         as: :json
    assert_response :success
    assert_equal true, response.parsed_body.fetch("contains")
    assert_includes RecordingStudio::Lists.items(@holding).map(&:id), @page.id

    post "/recording_studio_api/api/v1/lists/#{@shelf.id}/actions/list_add",
         headers: json_headers,
         params: { recording_id: @page.id },
         as: :json
    assert_response :success

    rows = list_rows(@page.id)
    assert_equal true, rows.fetch(@holding.id).fetch("contains")
    assert_equal true, rows.fetch(@shelf.id).fetch("contains")
    RecordingStudioLists::RequestCache.reset
    assert_equal(
      RecordingStudio::Lists.member_list_ids(lists: [@holding, @shelf], recording: @page),
      rows.select { |_id, row| row.fetch("contains") }.keys.to_set
    )

    get "/lists/#{@holding.id}"
    assert_response :success
    assert_includes response.body, @page.name

    get "/lists/#{@shelf.id}"
    assert_response :success
    assert_includes response.body, @page.name

    get "/"
    assert_response :success
    RecordingStudioLists::RequestCache.reset
    member_ids = RecordingStudio::Lists.member_list_ids(lists: [@holding, @shelf], recording: @page)
    html = Nokogiri::HTML(menu_html(@page))
    [@holding, @shelf].each do |list|
      button = html.css("button").find { |node| node.text.include?(list.name) }
      assert button, "web menu missing #{list.name}"
      check = button.at_css("svg")
      if member_ids.include?(list.id.to_s)
        assert_nil check["hidden"], "#{list.name} should be checked on the web menu"
      else
        assert check["hidden"], "#{list.name} should be unchecked on the web menu"
      end
      assert_equal true, rows.fetch(list.id).fetch("contains")
    end
  end

  test "card list_lists and the web menu agree for the same recording id after add and remove" do
    recording_id = @page.id

    post "/recording_studio_api/api/v1/lists/#{@holding.id}/actions/list_add",
         headers: json_headers,
         params: { recording_id: recording_id },
         as: :json
    assert_response :success
    assert_equal true, response.parsed_body.fetch("contains")
    assert_includes RecordingStudio::Lists.items(@holding).map(&:id), recording_id

    assert_card_matches_web(recording_id, holding: true, shelf: false)

    post "/recording_studio_api/api/v1/lists/#{@holding.id}/actions/list_remove",
         headers: json_headers,
         params: { recording_id: recording_id },
         as: :json
    assert_response :success
    assert_equal false, response.parsed_body.fetch("contains")
    refute_includes RecordingStudio::Lists.items(@holding).map(&:id), recording_id

    assert_card_matches_web(recording_id, holding: false, shelf: false)

    post "/recording_studio_api/api/v1/lists/#{@holding.id}/actions/list_remove",
         headers: json_headers,
         params: { recording_id: recording_id },
         as: :json
    assert_response :unprocessable_entity
    assert_includes response.body, "That isn't on this list."
    assert_card_matches_web(recording_id, holding: false, shelf: false)
  end

  private

  def json_headers
    { "Authorization" => "Bearer #{@token}", "Accept" => "application/json" }
  end

  def issue_token
    result = RecordingStudioApi::Services::IssueTestCredential.call(
      actor: @user,
      access_point_recording: @root,
      role: :edit,
      name: "lists-surfaces-#{SecureRandom.hex(4)}"
    )
    raise result.error if result.failure?

    api_client = result.value.fetch(:api_client)
    api_client.update!(owner: @user) if api_client.owner != @user
    result.value.fetch(:access_token)
  end

  def list_rows(recording_id)
    get "/recording_studio_api/api/v1/lists",
        headers: json_headers,
        params: { parent_id: @root.id, recording_id: recording_id }
    assert_response :success
    response.parsed_body.fetch("records").index_by { |row| row.fetch("id") }
  end

  def assert_card_matches_web(recording_id, holding:, shelf:)
    rows = list_rows(recording_id)
    assert_equal holding, rows.fetch(@holding.id).fetch("contains")
    assert_equal shelf, rows.fetch(@shelf.id).fetch("contains")
    RecordingStudioLists::RequestCache.reset
    assert_equal(
      RecordingStudio::Lists.member_list_ids(lists: [@holding, @shelf], recording: recording_id),
      rows.select { |_id, row| row.fetch("contains") }.keys.to_set
    )

    get "/"
    assert_response :success
    assert_includes response.body, @page.name
    html = Nokogiri::HTML(menu_html(@page))
    expected = { @holding => holding, @shelf => shelf }
    expected.each do |list, on_list|
      button = html.css("button").find { |node| node.text.include?(list.name) }
      assert button, "web menu missing #{list.name}"
      check = button.at_css("svg")
      if on_list
        assert_nil check["hidden"], "#{list.name} should be checked on the web menu"
      else
        assert check["hidden"], "#{list.name} should be unchecked on the web menu"
      end
    end
  end

  def menu_html(recording)
    get "/"
    frame = css_select("turbo-frame[id^='add-to-list-menu-frame-']").first
    get frame["src"], headers: { "Turbo-Frame" => frame["id"] }
    assert_response :success
    response.body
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
