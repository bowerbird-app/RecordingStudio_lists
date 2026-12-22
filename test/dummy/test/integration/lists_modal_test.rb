# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class ListsModalTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "lists-modal-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    sign_in @user
    @workspace = Workspace.create!(name: "Modal Workspace #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @user)
    grant_owner_access!(actor: @user, recording: @root)
    @list = RecordingStudio::Lists.create(parent: @root, name: "Shelf", actor: @user)
    select_root(@root)
  end

  test "home page opens the lists index in a navigable modal and still links to the full page" do
    get root_path

    assert_response :success
    assert_select "a[href='/lists']", text: "Open lists"
    assert_select "button[type=button][data-modal-id=lists-browser]", text: "Browse lists"
    assert_select "#lists-browser[data-controller='flat-pack--modal flat-pack--navigable']" do
      assert_select "turbo-frame#lists-browser-screen[src='/lists'][loading=lazy]"
    end
  end

  test "modal index keeps list names on the rows and List in the header" do
    get "/lists", headers: { "Turbo-Frame" => "lists-browser-screen" }

    assert_response :success
    assert_select "turbo-frame#lists-browser-screen" do
      assert_select "[data-fp-screen][data-title='Lists']"
      assert_select "[data-fp-screen-header-actions] a[href='/lists/new'][data-fp-nav=push]", text: "List"
      assert_select "a[href='/lists/#{@list.id}'][data-fp-nav=push]", text: "Shelf"
      assert_select "ul.flat-pack-list a[href='/lists/#{@list.id}/edit']", count: 0
      assert_select "ul.flat-pack-list button", text: "Delete list", count: 0
      assert_select "button[data-modal-id=new-list]", count: 0
    end
    assert_select "nav.flat-pack-page-nav", count: 0
  end

  test "modal show puts Edit list and Delete list in the header for an editor" do
    get "/lists/#{@list.id}", headers: { "Turbo-Frame" => "lists-browser-screen" }

    assert_response :success
    assert_select "[data-fp-screen-header-actions] a[href='/lists/#{@list.id}/edit'][data-fp-nav=push]",
                  text: "Edit list"
    assert_select "[data-fp-screen-header-actions] form[action='/lists/#{@list.id}']" do
      assert_select "input[name=_method][value=delete]"
      assert_select "button[type=submit][data-fp-nav=reset]", text: "Delete list"
    end
    assert_select "[data-fp-screen-header-actions] .fp-button-group-menu__panel form[action='/lists/#{@list.id}']" do
      assert_select "button.fp-menu-row[data-fp-nav=reset]", text: "Delete list"
    end
  end

  test "modal show hides Edit list and Delete list for a view-only actor" do
    viewer = User.create!(
      email: "lists-viewer-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    result = RecordingStudioAccessible.grant_access(
      recording: @root,
      actor: viewer,
      role: :view,
      manager_actor: @user
    )
    raise result.error if result.failure?

    sign_in viewer
    select_root(@root)

    get "/lists/#{@list.id}", headers: { "Turbo-Frame" => "lists-browser-screen" }

    assert_response :success
    assert_select "[data-fp-screen][data-title='Shelf']"
    assert_select "a", text: "Edit list", count: 0
    assert_select "button", text: "Delete list", count: 0
    assert_select "[data-fp-screen-header-actions]", count: 0
  end

  test "full-screen index and show keep list actions in page nav" do
    get "/lists"

    assert_response :success
    assert_select "nav.flat-pack-page-nav button[type=button][data-modal-id=new-list]", text: "List"
    assert_select "#new-list[data-controller*='flat-pack--navigable']"
    assert_select "ul.flat-pack-list a", text: "Shelf"
    assert_select "ul.flat-pack-list a", text: "Edit list", count: 0
    assert_select "button[aria-label='Actions']", count: 0

    get "/lists/#{@list.id}"

    assert_response :success
    assert_select "nav.flat-pack-page-nav a[href='/lists/#{@list.id}/edit']", text: "Edit list"
    assert_select "nav.flat-pack-page-nav form[action='/lists/#{@list.id}']" do
      assert_select "input[name=_method][value=delete]"
      assert_select "button[type=submit]", text: "Delete list"
    end
  end

  test "deleting a list from modal show returns to the modal index" do
    delete "/lists/#{@list.id}", headers: { "Turbo-Frame" => "lists-browser-screen" }

    assert_redirected_to "/lists"
    get "/lists", headers: { "Turbo-Frame" => "lists-browser-screen" }
    assert_response :success
    assert_select "[data-fp-screen][data-title='Lists']"
    assert_select "a", text: "Shelf", count: 0
    refute RecordingStudio::Recording.exists?(@list.id)
  end

  private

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
