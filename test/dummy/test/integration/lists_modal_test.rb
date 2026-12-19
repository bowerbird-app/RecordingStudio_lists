# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class ListsModalTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "home page opens the lists index in a navigable modal and still links to the full page" do
    user = User.create!(
      email: "lists-modal-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    sign_in user
    workspace = Workspace.create!(name: "Modal Workspace #{SecureRandom.hex(4)}")
    RecordingStudio.create_root_recording!(workspace, actor: user)

    get root_path

    assert_response :success
    assert_select "a[href='/lists']", text: "Open lists"
    assert_select "button[type=button][data-modal-id=lists-browser]", text: "Browse lists"
    assert_select "#lists-browser[data-controller='flat-pack--modal flat-pack--navigable']" do
      assert_select "turbo-frame#lists-browser-screen[src='/lists'][loading=lazy]"
    end
  end
end
