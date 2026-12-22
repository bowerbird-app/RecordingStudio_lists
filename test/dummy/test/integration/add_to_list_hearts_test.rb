# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class AddToListHeartsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "lists-hearts-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
    @root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "Hearts #{SecureRandom.hex(4)}"),
      actor: @user
    )
    grant_owner_access!(actor: @user, recording: @root)
    @saved = page_recording("Saved kit")
    @open = page_recording("Open kit")
    @list = RecordingStudio::Lists.create(parent: @root, name: "Press shelf", actor: @user)
    RecordingStudio::Lists.add(@list, @saved, actor: @user)
    sign_in @user
    select_root(@root)
  end

  test "hearts page preloads membership and lazy frames keep list forms off the first paint" do
    get "/hearts"

    assert_response :success
    assert_includes response.body, @saved.name
    assert_includes response.body, @open.name
    refute_includes response.body, "Press shelf"
    painted_forms = css_select("form[id^='add-to-list-']").reject { |form| form.ancestors("template").any? }
    assert_empty painted_forms
    assert_select "[data-controller='recording-studio-lists--add-to-list']", count: 4
    assert_select "turbo-frame[loading=lazy]", count: 2
    assert_select "turbo-frame[id^='add-to-list-modal-frame-'][src]", count: 0

    saved_heart = heart_for(@saved.name)
    open_heart = heart_for(@open.name)
    assert_equal 1, saved_heart.css("svg").size
    assert_equal 1, open_heart.css("svg").size
    assert_nil saved_heart["aria-pressed"]
    assert_nil open_heart["aria-pressed"]

    frame = css_select("turbo-frame[loading=lazy][id$='-#{@saved.id}']").first
    get frame["src"], headers: { "Turbo-Frame" => frame["id"] }

    assert_response :success
    assert_includes response.body, "Press shelf"
    assert_select "form[action='/lists/#{@list.id}/items/#{@saved.id}']"
  end

  private

  def page_recording(title)
    RecordingStudio.record!(
      action: "created",
      recordable: Page.new(title: "#{title} #{SecureRandom.hex(3)}"),
      root_recording: @root,
      parent_recording: @root,
      actor: @user
    ).recording
  end

  def heart_for(name)
    row = css_select("div.flex.items-center").find { |node| node.at_css("p")&.text == name }
    row.at_css("button.fp-hit-target")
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
