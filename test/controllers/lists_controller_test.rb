# frozen_string_literal: true

ENV["RAILS_ENV"] = "test"
require_relative "../test_helper"
require_relative "../dummy/config/environment"

require "devise/test/integration_helpers"
require "rails/test_help"

class ListsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "lists-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
    @workspace = Workspace.create!(name: "! Lists #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @user)
    grant_owner_access!(actor: @user, recording: @root)
    @page = RecordingStudio.record!(
      action: "created",
      recordable: Page.new(title: "Dezeen Board #{SecureRandom.hex(4)}"),
      root_recording: @root,
      parent_recording: @root,
      actor: @user
    ).recording
    sign_in @user
    select_root(@root)
  end

  test "index and new list screens render" do
    get "/lists"

    assert_response :success
    assert_select "h1", text: "Lists", count: 1
    assert_select "h3", text: "No lists yet."
    assert_includes response.body, "Home"
    assert_select "nav.flat-pack-page-nav a[href='/lists/new']", count: 0
    assert_select "nav.flat-pack-page-nav button[data-modal-id=new-list]", count: 0
    assert_select ".fp-button-group-menu__row a[href='/lists/new']", text: "List" do |links|
      assert_heroicon(links.first, "plus")
    end
    assert_select "#new-list[data-controller*='flat-pack--navigable']" do
      assert_select "turbo-frame#new-list-screen[src='/lists/new'][loading=lazy]"
    end
    assert_select "#lists-index" do
      assert_select "h3", text: "No lists yet."
    end
    assert_select "a", text: "New list", count: 0

    get "/lists/new"

    assert_response :success
    assert_select "h1", text: "New list", count: 1
    assert_includes response.body, "Lists"
    assert_includes response.body, "Name"
    assert_includes response.body, "Description"
    assert_select "div[class*='md:grid-cols-2']" do
      assert_select "form.flex.flex-col[class*='gap-(--stack-gap-md)']"
    end
    assert_select "input[name='list[name]']"
    assert_select "textarea[name='list[description]']"
    assert_create_list_waits_for_edits
    assert_select "input[name='idempotency_key']"
    assert_select "turbo-frame#new-list-screen", count: 0
  end

  test "new list dialog stays on the index" do
    get "/lists/new", headers: { "Turbo-Frame" => "new-list-screen" }

    assert_response :success
    assert_select "turbo-frame#new-list-screen" do
      assert_select "[data-fp-screen][data-title='New list']"
      assert_select "input[name='list[name]']"
      assert_select "textarea[name='list[description]']"
      assert_select "input[name='idempotency_key']"
      assert_create_list_waits_for_edits
    end
    assert_select "nav.flat-pack-page-nav", count: 0

    post "/lists",
         params: { list: { name: "  " }, idempotency_key: "dialog-blank-#{SecureRandom.hex(4)}" },
         headers: { "Turbo-Frame" => "new-list-screen" }

    assert_response :unprocessable_entity
    assert_equal "text/html", response.media_type
    assert_select "turbo-frame#new-list-screen" do
      assert_select "p", text: "Name can't be blank."
      assert_select "input[name='list[name]']"
      assert_create_list_waits_for_edits
    end
    refute_includes response.body, "Choose a place for this list first."

    post "/lists",
         params: {
           list: { name: "Dialog Shelf", description: "Kept" },
           idempotency_key: "dialog-create-#{SecureRandom.hex(4)}"
         },
         headers: { "Turbo-Frame" => "new-list-screen" }

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, 'target="lists-index"'
    assert_includes response.body, "Dialog Shelf"
    assert_includes response.body, 'action="flat_pack_modal_close"'
    assert_includes response.body, 'target="new-list"'
    assert_includes response.body, "List created."
    refute_includes response.headers["Location"].to_s, "/lists"

    get "/lists"

    assert_response :success
    assert_select "#lists-index a", text: "Dialog Shelf"
    assert_select "h3", text: "No lists yet.", count: 0
  end

  test "a dialog create with no current root stays in the dialog" do
    RecordingStudio::RootSwitchable.stub(:current_root_recording, nil) do
      post "/lists",
           params: {
             list: { name: "Homeless Shelf" },
             idempotency_key: "dialog-no-root-#{SecureRandom.hex(4)}"
           },
           headers: { "Turbo-Frame" => "new-list-screen" }
    end

    assert_response :unprocessable_entity
    assert_equal "text/html", response.media_type
    assert_select "turbo-frame#new-list-screen" do
      assert_select "[role=alert]", text: /Choose a place for this list first/
      assert_select "input[name='list[name]'][value='Homeless Shelf']"
    end
    refute(RecordingStudio::Lists.lists(@root).any? { |item| item.name == "Homeless Shelf" })
  end

  test "menu create stays JSON when a list dialog frame is also set" do
    post "/lists",
         params: {
           list: { name: "Menu Shelf" },
           idempotency_key: "menu-frame-#{SecureRandom.hex(4)}",
           recording_id: @page.id
         },
         headers: { "X-Lists-Menu" => "1", "Turbo-Frame" => "new-list-screen" }

    assert_response :created
    assert_equal "application/json", response.media_type
    body = JSON.parse(response.body)
    assert_equal "Menu Shelf", body["name"]
    refute_includes response.body, "flat_pack_modal_close"
  end

  test "a frame that is not a modal screen stays a full page" do
    get "/lists", headers: { "Turbo-Frame" => "lists-index" }

    assert_response :success
    assert_select "h1", text: "Lists", count: 1
    assert_select "nav.flat-pack-page-nav", count: 1
    assert_select "#new-list[data-controller*='flat-pack--navigable']"
    assert_select "nav.flat-pack-page-nav a[href='/lists/new']", count: 0
    assert_select ".fp-button-group-menu__row a[href='/lists/new']", text: "List"
    assert_includes response.body, "data-recording-studio-default-layout"
  end

  test "index new show and edit render inside any navigable modal" do
    list = create_list("Shelf")
    %w[team-lists library].each do |modal_id|
      frame = "#{modal_id}-screen"

      get "/lists", headers: { "Turbo-Frame" => frame }

      assert_response :success
      assert_modal_screen frame, title: "Lists"
      assert_select "[data-fp-screen-header-actions] a[href='/lists/new'][data-fp-nav=push]", text: "List"
      assert_select "a[href='/lists/#{list.id}'][data-fp-nav=push]", text: "Shelf"
      assert_select "ul.flat-pack-list a[href='/lists/#{list.id}/edit']", count: 0
      assert_select "ul.flat-pack-list form[action='/lists/#{list.id}']", count: 0
      assert_select "[data-controller='flat-pack--button-dropdown']", count: 0
      assert_select "div[class*='md:grid-cols-2']", count: 0
      assert_select "#new-list", count: 0
      assert_select "button[data-modal-id=new-list]", count: 0

      get "/lists/new", headers: { "Turbo-Frame" => frame }

      assert_response :success
      assert_modal_screen frame, title: "New list"
      assert_select "input[name='list[name]']"
      assert_select "textarea[name='list[description]']"
      assert_create_list_waits_for_edits
      assert_select "div[class*='md:grid-cols-2']", count: 0

      get "/lists/#{list.id}", headers: { "Turbo-Frame" => frame }

      assert_response :success
      assert_modal_screen frame, title: "Shelf"
      assert_includes css_select("turbo-frame##{frame}").first.to_html, "0 items"
      assert_select "nav.flat-pack-page-nav", count: 0
      assert_select "[data-fp-screen-header-actions] a[href='/lists/#{list.id}/edit'][data-fp-nav=push]",
                    text: "Edit"
      delete_selector = "[data-fp-screen-header-actions] .fp-button-dropdown__menu " \
                        "a[href='/lists/#{list.id}'][data-turbo-method=delete][data-fp-nav=reset]"
      assert_select delete_selector, text: "Delete"

      get "/lists/#{list.id}/edit", headers: { "Turbo-Frame" => frame }

      assert_response :success
      assert_modal_screen frame, title: "Edit list"
      assert_select "input[name='list[name]'][value=Shelf]"
      assert_select "form[action='/lists/#{list.id}']"
      assert_select "div[class*='md:grid-cols-2']", count: 0
    end
  end

  test "a modal show links a member out of the frame" do
    list = create_list("Linked")
    RecordingStudio::Lists.add(list, @page, actor: @user)
    frame = "team-lists-screen"

    with_appended_routes(proc { get "/pages/:id", to: "pages#show", as: :page }) do
      get "/lists/#{list.id}", headers: { "Turbo-Frame" => frame }

      assert_select "turbo-frame##{frame} a[href=?][data-turbo-frame=_top]",
                    "/pages/#{@page.recordable.id}",
                    text: @page.name
      assert_select "a[data-fp-nav=push][href=?]", "/pages/#{@page.recordable.id}", count: 0
    end
  end

  test "create update destroy and remove stay inside a host modal" do
    frame = "team-lists-screen"
    headers = { "Turbo-Frame" => frame }

    post "/lists",
         params: { list: { name: "  " }, idempotency_key: "modal-blank-#{SecureRandom.hex(4)}" },
         headers: headers

    assert_response :unprocessable_entity
    assert_modal_screen frame, title: "New list"
    assert_select "p", text: "Name can't be blank."

    post "/lists",
         params: {
           list: { name: "Modal Shelf", description: "Kept" },
           idempotency_key: "modal-create-#{SecureRandom.hex(4)}"
         },
         headers: headers

    assert_response :redirect
    show_path = URI.parse(response.headers["Location"]).path
    get show_path, headers: headers

    assert_response :success
    assert_modal_screen frame, title: "Modal Shelf"
    assert_modal_flash frame, "List created."
    assert_includes css_select("turbo-frame##{frame}").first.to_html, "Kept"
    assert_includes css_select("turbo-frame##{frame}").first.to_html, "0 items"
    list_id = show_path.split("/").last

    RecordingStudio::Lists.add(RecordingStudio::Lists.find(list_id), @page, actor: @user)
    delete "#{show_path}/items/#{@page.id}", headers: headers

    assert_redirected_to show_path
    get show_path, headers: headers

    assert_modal_screen frame, title: "Modal Shelf"
    assert_modal_flash frame, "Removed."
    refute_includes css_select("turbo-frame##{frame}").first.to_html, @page.name

    get "#{show_path}/edit", headers: headers

    assert_modal_screen frame, title: "Edit list"

    patch show_path,
          params: { list: { name: "  ", description: "Kept" } },
          headers: headers

    assert_response :unprocessable_entity
    assert_modal_screen frame, title: "Edit list"
    assert_select "p", text: "Name can't be blank."
    assert_equal "Modal Shelf", RecordingStudio::Lists.find(list_id).name

    patch show_path,
          params: { list: { name: "Renamed", description: "Notes" }, return_to: show_path },
          headers: headers

    assert_redirected_to show_path
    get show_path, headers: headers

    assert_modal_screen frame, title: "Renamed"
    assert_modal_flash frame, "List updated."

    delete show_path, headers: headers

    assert_redirected_to "/lists"
    refute RecordingStudio::Recording.exists?(list_id)
    get "/lists", headers: headers

    assert_modal_screen frame, title: "Lists"
    assert_modal_flash frame, "List deleted."
    assert_select "a", text: "Renamed", count: 0
    assert_select "a[href='/lists/new'][data-fp-nav=push]", text: "List"
  end

  test "a host modal create with no current root stays on the form" do
    frame = "team-lists-screen"
    RecordingStudio::RootSwitchable.stub(:current_root_recording, nil) do
      post "/lists",
           params: {
             list: { name: "Homeless Shelf" },
             idempotency_key: "modal-no-root-#{SecureRandom.hex(4)}"
           },
           headers: { "Turbo-Frame" => frame }
    end

    assert_response :unprocessable_entity
    assert_equal "text/html", response.media_type
    assert_modal_screen frame, title: "New list"
    assert_select "[role=alert]", text: /Choose a place for this list first/
    assert_select "input[name='list[name]'][value='Homeless Shelf']"
    refute_includes response.headers["Location"].to_s, "/lists"
  end

  test "a host modal index with no current root stays in the frame" do
    frame = "library-screen"
    RecordingStudio::RootSwitchable.stub(:current_root_recording, nil) do
      get "/lists", headers: { "Turbo-Frame" => frame }
    end

    assert_response :success
    assert_modal_screen frame, title: "Lists"
    assert_select "[role=alert]", text: /Choose a place for this list first/
    assert_select "h3", text: "No lists yet."
  end

  test "menu create stays JSON for a host modal frame" do
    post "/lists",
         params: {
           list: { name: "Menu Shelf" },
           idempotency_key: "menu-host-frame-#{SecureRandom.hex(4)}",
           recording_id: @page.id
         },
         headers: { "X-Lists-Menu" => "1", "Turbo-Frame" => "team-lists-screen" }

    assert_response :created
    assert_equal "application/json", response.media_type
    assert_equal "Menu Shelf", JSON.parse(response.body)["name"]
    refute_includes response.body, "flat_pack_modal_close"
    refute_includes response.body, "turbo-frame"
  end

  test "modal frames keep the same access denials as full pages" do
    list = create_list("Reading")
    other_list, = list_in_another_root
    frame = { "Turbo-Frame" => "team-lists-screen" }
    viewer = create_user("viewer")
    grant_access!(actor: viewer, recording: @root, role: :view, manager: @user)

    get "/lists/#{other_list.id}", headers: frame
    assert_response :not_found

    get "/lists/#{other_list.id}/edit", headers: frame
    assert_response :not_found

    sign_in viewer
    select_root(@root)

    get "/lists/#{list.id}", headers: frame
    assert_response :success
    assert_modal_screen "team-lists-screen", title: "Reading"
    assert_select "[data-fp-screen-header-actions] a[href='/lists/#{list.id}/edit']", count: 0
    assert_select "[data-fp-screen-header-actions] a[href='/lists/#{list.id}'][data-turbo-method=delete]", count: 0
    assert_select "a", text: "Edit", count: 0
    assert_select "a", text: "Delete", count: 0
    assert_select "button", text: "Delete", count: 0

    get "/lists/new", headers: frame
    assert_response :not_found

    get "/lists/#{list.id}/edit", headers: frame
    assert_response :not_found

    patch "/lists/#{list.id}", params: { list: { name: "Taken" } }, headers: frame
    assert_redirected_to "/lists"
    assert_equal "Reading", list.reload.name

    delete "/lists/#{other_list.id}", headers: frame
    assert_redirected_to "/lists"
    assert RecordingStudio::Recording.exists?(other_list.id)
  end

  test "empty list show renders empty copy without a delete control" do
    list = create_list("Bare Shelf")

    get "/lists/#{list.id}"

    assert_response :success
    assert_select "h1", text: "Bare Shelf", count: 1
    assert_includes response.body, "Bare Shelf"
    assert_includes response.body, "0 items"
    assert_select ".fp-empty-state" do
      assert_select "h3", text: "Nothing here yet."
    end
    assert_select "div[class*='md:grid-cols-2']", count: 0
    assert_select "[data-controller='flat-pack--trash-button']", count: 0
    assert_select "nav.flat-pack-page-nav a[href='/lists/#{list.id}/edit']", count: 0
    assert_select "nav.flat-pack-page-nav a", text: "Delete", count: 0
    assert_select ".fp-button-group-menu__row a[href='/lists/#{list.id}/edit']", text: "Edit"
    assert_select ".fp-button-dropdown__menu a[href='/lists/#{list.id}'][data-turbo-method=delete]",
                  text: "Delete"
    assert_select "button", text: "Delete this list?", count: 0
    assert_select "form[data-turbo-confirm]", count: 0
    assert_includes response.body, "Lists"
  end

  test "delete list from the more menu sends delete and removes the list" do
    list = create_list("Spare Shelf")

    get "/lists/#{list.id}"

    assert_response :success
    delete_link = css_select(".fp-button-dropdown__menu a[href='/lists/#{list.id}']").find do |link|
      link.text.include?("Delete")
    end
    assert delete_link, "expected Delete in the More menu"
    assert_equal "delete", delete_link["data-turbo-method"]

    delete delete_link["href"]

    assert_redirected_to "/lists"
    refute RecordingStudio::Recording.exists?(list.id)
    follow_redirect!
    assert_select "a", text: "Spare Shelf", count: 0
  end

  test "show links a member the host can route and leaves the rest as text" do
    list = create_list("Linked")
    RecordingStudio::Lists.add(list, @page, actor: @user)
    show_path = "/lists/#{list.id}"

    get show_path

    assert_response :success
    assert_includes response.body, @page.name
    assert_select "a", text: @page.name, count: 0

    with_appended_routes(proc { get "/recordings/:id", to: "recordings#show", as: :recording }) do
      get show_path

      assert_select "a[href=?]", "/recordings/#{@page.id}", text: @page.name
    end

    with_appended_routes(proc { get "/pages/:id", to: "pages#show", as: :page }) do
      get show_path

      assert_select "a[href=?]", "/pages/#{@page.recordable.id}", text: @page.name
      assert_select "a[href=?]", "/recordings/#{@page.id}", text: @page.name, count: 0
    end
  end

  test "show falls back to Missing when a member recording is gone" do
    list = create_list("Broken")
    original_find = RecordingStudio::Lists.method(:find)
    original_items = RecordingStudio::Lists.method(:items)
    RecordingStudio::Lists.define_singleton_method(:find) { |*| list }
    RecordingStudio::Lists.define_singleton_method(:items) { |_list, **| [nil] }

    get "/lists/#{list.id}"

    assert_response :success
    assert_includes response.body, "Missing"
    assert_select "[data-controller='flat-pack--trash-button']", count: 0
  ensure
    RecordingStudio::Lists.define_singleton_method(:find, original_find)
    RecordingStudio::Lists.define_singleton_method(:items, original_items)
  end

  test "create with no current root keeps the choose-place response" do
    RecordingStudio::RootSwitchable.stub(:current_root_recording, nil) do
      post "/lists", params: {
        list: { name: "Homeless Shelf" },
        idempotency_key: "no-root-#{SecureRandom.hex(4)}"
      }
    end

    assert_response :redirect
    assert_redirected_to "/lists"
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Choose a place for this list first."
    refute(RecordingStudio::Lists.lists(@root).any? { |item| item.name == "Homeless Shelf" })
  end

  test "create show add remove and delete" do
    post "/lists", params: { list: { name: "  " }, idempotency_key: "blank-#{SecureRandom.hex(4)}" }

    assert_response :unprocessable_entity
    assert_select "p", text: "Name can't be blank."
    assert_create_list_waits_for_edits

    key = "create-#{SecureRandom.hex(4)}"
    post "/lists", params: {
      list: { name: "Reading", description: "Magazines" },
      idempotency_key: key
    }

    assert_response :redirect
    show_path = URI.parse(response.headers["Location"]).path
    follow_redirect!

    assert_response :success
    assert_includes response.body, "Reading"
    assert_includes response.body, "Magazines"
    assert_includes response.body, "0 items"
    assert_includes response.body, "List created."

    post "/lists", params: {
      list: { name: "Duplicate", description: "Ignored" },
      idempotency_key: key
    }

    assert_redirected_to show_path
    assert_equal 1, RecordingStudio::Lists::List.where(name: "Reading").count

    get "/lists"
    assert_includes response.body, "Reading"
    assert_select "th", text: "Updated", count: 0
    assert_select "table", count: 0
    list_id = show_path.split("/").last
    assert_select "div[class*='md:grid-cols-2']" do
      assert_select card_with_visible_frame do
        assert_select "div[class*='p-[var(--card-padding-md)]']" do
          assert_select "ul.flat-pack-list" do |lists|
            assert_flatpack_list_has_no_row_gap(lists.first)
            assert_select "a", text: "Reading"
            assert_select "li" do |items|
              assert_includes items.first["class"], "items-center"
              refute_includes items.first["class"], "!items-center"
              assert_select "button[aria-label='Actions']", count: 0
              assert_select "a[href=?]", "/lists/#{list_id}/edit", count: 0
              assert_select "button", text: "Delete", count: 0
            end
          end
        end
      end
    end
    assert_select "ul.flat-pack-list a", text: "Edit", count: 0
    assert_select "ul.flat-pack-list button", text: "Delete", count: 0
    assert_select "nav.flat-pack-page-nav a[href='/lists/new']", count: 0
    assert_select ".fp-button-group-menu__row a[href='/lists/new']", text: "List"
    assert_select "[data-controller='flat-pack--trash-button']", count: 0
    refute_theme_border_width
    assert_select "nav.flat-pack-page-nav" do
      assert_select "a", text: "Sign out", count: 0
      assert_select "a", text: "Lists", count: 0
      assert_select "[data-controller='recording-studio-root-switchable--root-switch-dropdown']", count: 0
    end
    assert_select "button", text: "Add to list", count: 0

    post "#{show_path}/items", params: { recording_id: @page.id }

    assert_redirected_to show_path
    follow_redirect!

    assert_includes response.body, @page.name
    assert_includes response.body, "1 item"
    assert_includes response.body, "Added."
    assert_select "div[class*='md:grid-cols-2']" do
      assert_select card_with_visible_frame do
        assert_select "div[class*='p-[var(--card-padding-md)]']" do
          assert_select "ul.flat-pack-list" do |lists|
            assert_flatpack_list_has_no_row_gap(lists.first)
          end
        end
      end
    end
    refute_theme_border_width
    assert_select "table", count: 0
    assert_select "select[name='recording_id']", count: 0
    assert_select "button", text: "Remove", count: 0
    assert_select "nav.flat-pack-page-nav" do
      assert_select "a", text: "Sign out", count: 0
      assert_select "a", text: "Lists", count: 0
      assert_select "[data-controller='recording-studio-root-switchable--root-switch-dropdown']", count: 0
    end
    assert_select "li", text: /#{Regexp.escape(@page.name)}/ do |items|
      assert_includes items.first["class"], "items-center"
      refute_includes items.first["class"], "!items-center"
      assert_select "[data-controller='flat-pack--trash-button'][aria-label='Remove'][data-fp-expand=left]"
      assert_select "form[action=?]", "#{show_path}/items/#{@page.id}" do
        assert_select "input[name=_method][value=delete]"
        assert_select "button", text: "Confirm"
      end
      assert_select "a", text: @page.name, count: 0
    end
    assert_select "[data-controller='flat-pack--trash-button']", count: 1
    assert_select "nav.flat-pack-page-nav a[href='#{show_path}/edit']", count: 0
    assert_select ".fp-button-group-menu__row a[href='#{show_path}/edit']", text: "Edit" do |links|
      assert_select links.first, "svg", count: 0
    end
    delete_selector = ".fp-button-dropdown__menu a[href=?][data-turbo-method=delete]"
    assert_select delete_selector, show_path, text: "Delete" do |links|
      assert_select links.first, "svg", count: 0
      refute_equal "reset", links.first["data-fp-nav"]
    end

    delete "#{show_path}/items/#{@page.id}"

    assert_redirected_to show_path
    assert RecordingStudio::Recording.exists?(@page.id)
    follow_redirect!
    assert_includes response.body, "Removed."

    delete "#{show_path}/items/#{@page.id}"

    assert_redirected_to show_path
    follow_redirect!
    assert_select "p", text: "That isn't on this list."

    delete show_path

    assert_redirected_to "/lists"
    refute RecordingStudio::Recording.exists?(list_id)
    assert RecordingStudio::Recording.exists?(@page.id)
    follow_redirect!
    assert_includes response.body, "List deleted."
  end

  test "add to list menu posts back to the current page" do
    alpha = create_list("Alpha")
    zebra = create_list("Zebra")
    RecordingStudio::Lists.add(alpha, @page, actor: @user)

    queries = sql_during { get "/" }

    assert_response :success
    membership_queries = queries.count { |sql| sql.include?("recording_studio_list_items") }
    assert_equal 0, membership_queries
    assert_select "button", text: "Add to list" do |buttons|
      assert_heroicon(buttons.first, "chevron-down")
      refute_includes buttons.first["class"], "fp-hit-target"
      assert_includes buttons.first["class"], "rounded-[var(--button-border-radius)]"
    end
    assert_select "button.fp-hit-target[aria-label='Add to list']" do |buttons|
      button = buttons.first
      assert_includes button["class"], "rounded-[var(--button-round-border-radius)]"
      assert_includes button["class"], "p-[var(--button-icon-only-padding-md)]"
      assert_includes button["class"], "h-[var(--button-round-size-md)]"
      assert_includes button["class"], "w-[var(--button-round-size-md)]"
      assert_heroicon(button, "heart")
      assert_equal 1, css_select(button, "svg").size
      assert_nil button["aria-pressed"]
      assert_select button, "span", count: 0
    end
    assert_includes response.body, "controllers/recording_studio_lists/add_to_list_controller"
    assert_select "[data-controller='recording-studio-lists--add-to-list']"
    assert_select "[data-recording-studio-lists--add-to-list-recording-id-value=?]", @page.id
    assert_select "[data-recording-studio-lists--add-to-list-menu-id-value]"
    assert_select "[data-flat-pack--button-dropdown-target=menu][id^='add-to-list-menu-']"
    assert_select "[role=dialog][aria-modal=false]"
    assert_select "button[aria-haspopup=dialog]", text: "Add to list"
    assert_select "[data-flat-pack--button-dropdown-target=menu][class*='min-w-[18rem]']"
    assert_select "[data-recording-studio-lists--add-to-list-target=menu]"
    assert_select "turbo-frame[id^='add-to-list-menu-frame-'][loading=lazy]", count: 2
    assert_empty first_paint_list_forms
    refute_includes response.body, "Alpha"
    refute_includes response.body, "Zebra"
    assert_select "[role=separator]", count: 0

    get_add_to_list_menu(@page, sequence: 1)

    assert_response :success
    assert_select "turbo-frame#add-to-list-menu-frame-1-#{@page.id}"
    assert_select "[role=separator]", count: 1
    assert_select ".fp-button-dropdown__form[hidden][data-recording-studio-lists--add-to-list-target=create-panel]"
    assert_select "button[type=button][form=?]", "add-to-list-1-#{alpha.id}", text: "Alpha" do |buttons|
      refute_includes buttons.first["class"], "[&>svg]:order-last"
      assert_equal "true", buttons.first["data-flat-pack-dropdown-keep-open"]
      check = assert_heroicon(buttons.first, "check")
      assert_includes check["class"], "ms-auto"
      assert_nil check["hidden"]
    end
    assert_select "form#add-to-list-1-#{alpha.id}[action=?]", "/lists/#{alpha.id}/items/#{@page.id}" do
      assert_select "input[name=_method][value=delete]"
      assert_select "input[name=recording_id][value=?]", @page.id
      assert_select "input[name=return_to][value=?]", "/"
    end
    assert_select "form#add-to-list-1-#{zebra.id}[method=post][action=?]", "/lists/#{zebra.id}/items" do
      assert_select "input[name=recording_id][value=?]", @page.id
      assert_select "input[name=return_to][value=?]", "/"
      assert_select "input[name=_method]", count: 0
    end
    assert_select "button[type=button][form=?]", "add-to-list-1-#{zebra.id}", text: "Zebra" do |buttons|
      refute_includes buttons.first["class"], "[&>svg]:order-last"
      assert_equal "true", buttons.first["data-flat-pack-dropdown-keep-open"]
      check = assert_heroicon(buttons.first, "check")
      assert_includes check["class"], "ms-auto"
      refute_nil check["hidden"]
    end
    assert_select "[data-recording-studio-lists--add-to-list-target=reveal]", text: "List"
    new_list = css_select("[data-recording-studio-lists--add-to-list-target=reveal]").first
    query = Rack::Utils.parse_query(URI.parse(new_list["href"]).query)
    assert_equal @page.id.to_s, query["recording_id"]
    assert_equal "/", query["return_to"]
    assert_heroicon(new_list, "plus")
    refute_includes response.body, "flat-pack--icon"
    refute_includes response.body, "icon-name-value"
    assert_select ".fp-button-dropdown__form[hidden][data-recording-studio-lists--add-to-list-target=create-panel]" do
      assert_select "form[data-recording-studio-lists--add-to-list-target=create]" do
        assert_select "input[name='list[name]']"
        assert_select "input[name=recording_id][value=?]", @page.id
        assert_select "button", text: "Save"
        assert_select "label", text: "Name"
      end
    end
    assert_includes response.body, 'data-blank-name="Name can&#39;t be blank."'
    assert_match(/data-save-failed="/, response.body)

    get "/lists"
    assert_select "button", text: "Add to list", count: 0
  end

  test "add to list popover stretches the name field and still offers save" do
    get_add_to_list_menu(@page, sequence: 1)

    assert_response :success
    panel = ".fp-button-dropdown__form[data-recording-studio-lists--add-to-list-target=create-panel]"
    form = "form[data-recording-studio-lists--add-to-list-target=create]"
    assert_select "#{panel} #{form}" do
      assert_select "[class~=items-stretch]" do
        assert_select ".flat-pack-input-wrapper" do
          assert_select "label", text: "Name"
          assert_select "input[name='list[name]'][data-recording-studio-lists--add-to-list-target=name]"
        end
        assert_select "[class~=items-start] button[type=submit]", text: "Save"
      end
    end
  end

  test "icon only trigger uses copy or custom text and its menu adds" do
    list = create_list("Heart Shelf")

    get "/"

    assert_response :success
    heart = css_select("[data-controller='recording-studio-lists--add-to-list']").find do |node|
      node.at_css("button.fp-hit-target")
    end
    assert heart.at_css("[role=dialog]")
    get_add_to_list_menu(@page, sequence: 2)
    form = css_select("form[action='/lists/#{list.id}/items']").first
    view = @controller.view_context

    I18n.backend.store_translations(
      :en,
      recording_studio: {
        lists: {
          add_to_list: {
            trigger: "HOST Add to list",
            icon_only: "Saved for later"
          }
        }
      }
    )
    blank = view.recording_studio_add_to_list(@page, parent: @root, icon: "heart", icon_only: true, text: "")
    named = view.recording_studio_add_to_list(@page, parent: @root, icon: "heart", icon_only: true, text: "Keep this")
    labeled = view.recording_studio_add_to_list(@page, parent: @root)

    assert_includes blank, 'aria-label="Saved for later"'
    refute_includes blank, "HOST Add to list"
    assert_includes named, 'aria-label="Keep this"'
    refute_includes named, "Saved for later"
    assert_includes labeled, "HOST Add to list"
    assert_heroicon(Nokogiri::HTML.fragment(labeled).at_css("button"), "chevron-down")
    refute_includes labeled, "fp-hit-target"

    error = assert_raises(ArgumentError) do
      view.recording_studio_add_to_list(@page, parent: @root, icon: "heart", icon_only: true, show_chevron: true)
    end
    assert_match(/chevron/i, error.message)
    presentation = assert_raises(ArgumentError) do
      view.recording_studio_add_to_list(@page, parent: @root, presentation: :drawer)
    end
    assert_match(/presentation/, presentation.message)

    post form["action"], params: { recording_id: @page.id, return_to: "/" }

    assert_redirected_to "/"
    assert_includes RecordingStudio::Lists.items(list).map(&:id), @page.id
  ensure
    I18n.reload!
  end

  test "rendering many hearts does not repeat accessible list queries or stamp list forms" do
    lists = 3.times.map { |index| create_list("Shelf #{index}") }
    pages = 6.times.map do |index|
      RecordingStudio.record!(
        action: "created",
        recordable: Page.new(title: "Heart #{index} #{SecureRandom.hex(3)}"),
        root_recording: @root,
        parent_recording: @root,
        actor: @user
      ).recording
    end
    RecordingStudio::Lists.add(lists.first, pages.first, actor: @user)

    queries = sql_during { get "/hearts" }

    assert_response :success
    heart_count = pages.size + 1
    assert_select "[data-controller='recording-studio-lists--add-to-list']", count: heart_count * 2
    assert_select "turbo-frame[loading=lazy]", count: heart_count
    assert_select "form[id^='add-to-list-'][id*='-#{lists.first.id}']", count: 0
    lists.each { |list| refute_includes response.body, list.name }

    list_child_queries = queries.count do |sql|
      sql.include?("recording_studio_recordings") && sql.include?("RecordingStudio::Lists::List")
    end
    membership_queries = queries.count { |sql| sql.include?("recording_studio_list_items") }
    access_queries = queries.count { |sql| sql.include?("recording_studio_access") }

    assert_operator list_child_queries, :<=, 2
    assert_equal 1, membership_queries
    assert_operator access_queries, :<=, 4
  end

  test "lazy add to list menu toggles membership and the heart stays the same" do
    list = create_list("Heart Shelf")

    get "/"
    heart = css_select("button.fp-hit-target[aria-label='Add to list']").first
    assert_equal 1, css_select(heart, "svg").size
    assert_nil heart["aria-pressed"]

    get_add_to_list_menu(@page, sequence: 2)
    assert_select "form#add-to-list-2-#{list.id}[action=?]", "/lists/#{list.id}/items"

    post "/lists/#{list.id}/items",
         params: { recording_id: @page.id, return_to: "/" },
         headers: { "X-Lists-Menu" => "1", "Accept" => "text/html" }
    assert_response :no_content
    assert_includes RecordingStudio::Lists.items(list).map(&:id), @page.id

    get "/"
    heart = css_select("button.fp-hit-target[aria-label='Add to list']").first
    assert_equal 1, css_select(heart, "svg").size
    assert_nil heart["aria-pressed"]

    get_add_to_list_menu(@page, sequence: 2)
    assert_select "form#add-to-list-2-#{list.id}[action=?]", "/lists/#{list.id}/items/#{@page.id}"
    check = css_select("button[form='add-to-list-2-#{list.id}'] svg").first
    assert_nil check["hidden"]

    delete "/lists/#{list.id}/items/#{@page.id}",
           params: { recording_id: @page.id, return_to: "/" },
           headers: { "X-Lists-Menu" => "1", "Accept" => "text/html" }
    assert_response :no_content

    get "/"
    heart = css_select("button.fp-hit-target[aria-label='Add to list']").first
    assert_equal 1, css_select(heart, "svg").size
    assert_nil heart["aria-pressed"]
  end

  test "web add to list menu hides the empty copy when there are no lists" do
    get_add_to_list_menu(@page, sequence: 1)

    assert_response :success
    empty = css_select("[data-recording-studio-lists--add-to-list-target=empty]").first
    refute_nil empty
    refute_nil empty["hidden"]
    assert_select "[data-recording-studio-lists--add-to-list-target=reveal]", text: "List"
  end

  test "add to list menu rejects a missing recording" do
    get "/lists/add_to_list_menu", params: { recording_id: SecureRandom.uuid, sequence: 1 }

    assert_response :not_found
  end

  test "adding from the menu stays on the return path" do
    list = create_list("Reading")

    post "/lists/#{list.id}/items", params: { recording_id: @page.id, return_to: "/docs/methods" }

    assert_redirected_to "/docs/methods"
    follow_redirect!
    assert_includes response.body, "Added."
    assert_includes RecordingStudio::Lists.items(list).map(&:id), @page.id

    stranger = create_user("elsewhere-owner")
    other = Workspace.create!(name: "Z Lists #{SecureRandom.hex(4)}")
    other_root = RecordingStudio.create_root_recording!(other, actor: stranger)
    other_page = RecordingStudio.record!(
      action: "created",
      recordable: Page.new(title: "Elsewhere #{SecureRandom.hex(4)}"),
      root_recording: other_root,
      parent_recording: other_root,
      actor: stranger
    ).recording

    post "/lists/#{list.id}/items", params: { recording_id: other_page.id, return_to: "/docs/methods" }

    assert_redirected_to "/docs/methods"
    follow_redirect!
    assert_includes response.body, "Pick something to add."

    post "/lists/#{list.id}/items", params: { recording_id: @page.id, return_to: "https://evil.test/phish" }

    assert_redirected_to "/lists/#{list.id}"

    delete "/lists/#{list.id}/items/#{@page.id}", params: { return_to: "/docs/methods" }

    assert_redirected_to "/docs/methods"
    follow_redirect!
    assert_includes response.body, "Removed."
    refute_includes RecordingStudio::Lists.items(list).map(&:id), @page.id

    post "/lists/#{list.id}/items",
         params: { recording_id: @page.id },
         headers: { "X-Lists-Menu" => "1" }

    assert_response :no_content
    assert_includes RecordingStudio::Lists.items(list).map(&:id), @page.id

    delete "/lists/#{list.id}/items/#{@page.id}", headers: { "X-Lists-Menu" => "1" }

    assert_response :no_content
    refute_includes RecordingStudio::Lists.items(list).map(&:id), @page.id
  end

  test "new list can carry a recording home" do
    get "/lists/new", params: { recording_id: @page.id, return_to: "https://evil.test/phish" }

    assert_select "input[name=recording_id][value=?]", @page.id
    assert_select "input[name=return_to]", count: 0

    get "/lists/new", params: { recording_id: @page.id, return_to: "/docs/install" }

    assert_select "input[name=return_to][value=?]", "/docs/install"

    post "/lists", params: {
      list: { name: "  " },
      idempotency_key: "blank-#{SecureRandom.hex(4)}",
      recording_id: @page.id,
      return_to: "/docs/install"
    }

    assert_response :unprocessable_entity
    assert_select "input[name=recording_id][value=?]", @page.id
    assert_select "input[name=return_to][value=?]", "/docs/install"

    post "/lists", params: {
      list: { name: "From the page", description: "Magazines" },
      idempotency_key: "carry-#{SecureRandom.hex(4)}",
      recording_id: @page.id,
      return_to: "/docs/methods"
    }

    assert_redirected_to "/docs/methods"
    follow_redirect!
    assert_includes response.body, "List created."
    list = RecordingStudio::Lists.lists(@root).find { |item| item.name == "From the page" }
    assert_includes RecordingStudio::Lists.items(list).map(&:id), @page.id

    post "/lists", params: {
      list: { name: "Stay here" },
      idempotency_key: "stay-#{SecureRandom.hex(4)}",
      recording_id: @page.id,
      return_to: "//evil.test"
    }

    assert_response :redirect
    assert_match %r{\A/lists/}, URI.parse(response.headers["Location"]).path
  end

  test "creating from the menu adds the recording without leaving" do
    post "/lists",
         params: {
           list: { name: "From the menu" },
           idempotency_key: "menu-#{SecureRandom.hex(4)}",
           recording_id: @page.id
         },
         headers: { "X-Lists-Menu" => "1" }

    assert_response :created
    body = JSON.parse(response.body)
    list = RecordingStudio::Lists.lists(@root).find { |item| item.name == "From the menu" }
    assert_equal list.id, body["id"]
    assert_equal "From the menu", body["name"]
    assert_equal "/lists/#{list.id}/items", body["add_url"]
    assert_equal "/lists/#{list.id}/items/#{@page.id}", body["remove_url"]
    assert_includes RecordingStudio::Lists.items(list).map(&:id), @page.id

    assert_no_difference -> { RecordingStudio::Lists::List.count } do
      post "/lists",
           params: {
             list: { name: "  " },
             idempotency_key: "blank-menu-#{SecureRandom.hex(4)}",
             recording_id: @page.id
           },
           headers: { "X-Lists-Menu" => "1" }
    end

    assert_response :unprocessable_entity
    assert_equal "Name can't be blank.", JSON.parse(response.body)["error"]
  end

  test "layout falls back to the recording studio default" do
    with_layouts(lists: nil, core: nil) do
      get "/lists"

      assert_response :success
      assert_select "body[data-recording-studio-default-layout='true']", count: 1
      assert_select "h1", text: "Lists", count: 1
    end
  end

  test "core layout applies when the lists layout is nil" do
    with_layouts(lists: nil, core: "application") do
      get "/lists"

      assert_response :success
      assert_includes response.body, "min-h-screen"
      assert_select "body[data-recording-studio-default-layout]", count: 0
    end
  end

  test "a lists layout string overrides the core layout" do
    with_layouts(lists: "application", core: "recording_studio/default_layout") do
      get "/lists"

      assert_response :success
      assert_includes response.body, "min-h-screen"
      assert_select "body[data-recording-studio-default-layout]", count: 0
    end
  end

  test "a keyword layout callable overrides the core layout" do
    callable = lambda do |controller:|
      controller.controller_path == "recording_studio_lists/lists" ? "application" : nil
    end

    with_layouts(lists: callable, core: nil) do
      get "/lists"

      assert_response :success
      assert_includes response.body, "min-h-screen"
      assert_select "body[data-recording-studio-default-layout]", count: 0
    end
  end

  test "a false lists layout renders the screen without a layout" do
    with_layouts(lists: false, core: "recording_studio/default_layout") do
      get "/lists"

      assert_response :success
      assert_includes response.body, "No lists yet."
      refute_includes response.body, "<html"
      assert_select "body[data-recording-studio-default-layout]", count: 0
    end
  end

  test "edit and update revise the list" do
    list = RecordingStudio::Lists.create(
      parent: @root,
      name: "Reading",
      description: "Magazines",
      actor: @user
    )

    get "/lists/#{list.id}/edit", params: { return_to: "https://evil.test/phish" }

    assert_response :success
    assert_select "input[name=return_to]", count: 0

    get "/lists/#{list.id}/edit", params: { return_to: "/docs/methods" }

    assert_response :success
    assert_select "h1", text: "Edit list", count: 1
    assert_select "input[name='list[name]'][value=?]", "Reading"
    assert_select "textarea[name='list[description]']", text: "Magazines"
    assert_select "label", text: "Name"
    assert_select "label", text: "Description"
    assert_select "form[action=?]", "/lists/#{list.id}" do
      assert_select "input[name=_method][value=patch]"
      assert_select "input[name=return_to][value=?]", "/docs/methods"
    end
    assert_select "div[class*='md:grid-cols-2']" do
      assert_select "form.flex.flex-col[class*='gap-(--stack-gap-md)']"
    end
    assert_select "button", text: "Save"
    assert_select "nav.flat-pack-page-nav a[href='/lists']"

    patch "/lists/#{list.id}", params: {
      list: { name: "  ", description: "Kept" },
      return_to: "/docs/methods"
    }

    assert_response :unprocessable_entity
    assert_select "p", text: "Name can't be blank."
    assert_select "h1", text: "Edit list"
    assert_equal "Reading", list.reload.recordable.name
    assert_equal "Magazines", list.recordable.description

    patch "/lists/#{list.id}", params: {
      list: { name: "Updated", description: "New notes" },
      return_to: "/docs/methods"
    }

    assert_redirected_to "/docs/methods"
    follow_redirect!
    assert_includes response.body, "List updated."
    list.reload
    assert_equal "Updated", list.name
    assert_equal "New notes", list.recordable.description

    patch "/lists/#{list.id}", params: {
      list: { name: "From the index", description: "Still here" },
      return_to: "https://evil.test/phish"
    }

    assert_redirected_to "/lists"
    follow_redirect!
    assert_includes response.body, "List updated."
    assert_includes response.body, "From the index"

    get "/lists/#{@page.id}/edit"

    assert_response :not_found

    patch "/lists/#{@page.id}", params: { list: { name: "Nope" } }

    assert_redirected_to "/lists"
    follow_redirect!
    assert_includes response.body, "That list is missing."
    assert_equal "From the index", list.reload.name
  end

  test "member actions deny another root's list id" do
    other_list, other_page, owner = list_in_another_root
    RecordingStudio::Lists.add(other_list, other_page, actor: owner)
    other_id = other_list.id
    original_name = other_list.name

    get "/lists/#{other_id}"
    assert_response :not_found

    get "/lists/#{other_id}/edit"
    assert_response :not_found

    post "/lists/#{other_id}/items", params: { recording_id: @page.id }
    assert_response :not_found
    refute_includes RecordingStudio::Lists.items(other_list).map(&:id), @page.id

    delete "/lists/#{other_id}/items/#{other_page.id}"
    assert_response :not_found
    assert_includes RecordingStudio::Lists.items(other_list).map(&:id), other_page.id

    patch "/lists/#{other_id}", params: { list: { name: "Taken" } }
    assert_redirected_to "/lists"
    follow_redirect!
    assert_includes response.body, "That list is missing."
    assert_equal original_name, other_list.reload.name

    delete "/lists/#{other_id}"
    assert_redirected_to "/lists"
    follow_redirect!
    assert_includes response.body, "That list is missing."
    assert RecordingStudio::Recording.exists?(other_id)

    post "/lists/#{other_id}/items",
         params: { recording_id: @page.id },
         headers: { "X-Lists-Menu" => "1" }
    assert_response :not_found
  end

  test "index only includes lists the actor can view under the current root" do
    create_list("Visible Shelf")
    other_list, = list_in_another_root

    get "/lists"

    assert_response :success
    assert_includes response.body, "Visible Shelf"
    refute_includes response.body, other_list.name

    select_root(other_list.root_recording)
    get "/lists"

    assert_response :success
    refute_includes response.body, other_list.name
    refute_includes response.body, "Visible Shelf"
  end

  test "member actions deny a current-root list the actor cannot access" do
    other_list, other_page, owner = list_in_another_root
    RecordingStudio::Lists.add(other_list, other_page, actor: owner)
    select_root(other_list.root_recording)
    other_id = other_list.id
    original_name = other_list.name

    get "/lists/#{other_id}"
    assert_response :not_found

    get "/lists/#{other_id}/edit"
    assert_response :not_found

    post "/lists/#{other_id}/items", params: { recording_id: @page.id }
    assert_response :not_found
    refute_includes RecordingStudio::Lists.items(other_list).map(&:id), @page.id

    delete "/lists/#{other_id}/items/#{other_page.id}"
    assert_response :not_found
    assert_includes RecordingStudio::Lists.items(other_list).map(&:id), other_page.id

    patch "/lists/#{other_id}", params: { list: { name: "Taken" } }
    assert_redirected_to "/lists"
    follow_redirect!
    assert_includes response.body, "That list is missing."
    assert_equal original_name, other_list.reload.name

    delete "/lists/#{other_id}"
    assert_redirected_to "/lists"
    follow_redirect!
    assert_includes response.body, "That list is missing."
    assert RecordingStudio::Recording.exists?(other_id)
  end

  test "view access can show and cannot open edit or change the list" do
    list = create_list("Reading")
    RecordingStudio::Lists.add(list, @page, actor: @user)
    viewer = create_user("viewer")
    grant_access!(actor: viewer, recording: @root, role: :view, manager: @user)
    sign_in viewer
    select_root(@root)

    get "/lists/#{list.id}"
    assert_response :success
    assert_includes response.body, "Reading"
    assert_select "a", text: "Edit", count: 0
    assert_select "a", text: "Delete", count: 0
    assert_select "button", text: "Delete", count: 0
    assert_select "form[action='/lists/#{list.id}']", count: 0

    get "/lists"

    assert_response :success
    assert_includes response.body, "Reading"
    assert_select "ul.flat-pack-list a", text: "Edit", count: 0
    assert_select "ul.flat-pack-list button", text: "Delete", count: 0

    get "/lists/new"
    assert_response :not_found

    post "/lists", params: {
      list: { name: "Viewer Shelf" },
      idempotency_key: "viewer-#{SecureRandom.hex(4)}"
    }
    assert_response :not_found
    refute(RecordingStudio::Lists.lists(@root).any? { |item| item.name == "Viewer Shelf" })

    get "/lists/#{list.id}/edit"
    assert_response :not_found

    patch "/lists/#{list.id}", params: { list: { name: "Taken", description: "Nope" } }
    assert_redirected_to "/lists"
    follow_redirect!
    assert_includes response.body, "That list is missing."
    assert_equal "Reading", list.reload.name

    post "/lists/#{list.id}/items", params: { recording_id: @page.id }
    assert_response :not_found

    delete "/lists/#{list.id}/items/#{@page.id}"
    assert_response :not_found
    assert_includes RecordingStudio::Lists.items(list).map(&:id), @page.id

    delete "/lists/#{list.id}"
    assert_redirected_to "/lists"
    follow_redirect!
    assert_includes response.body, "That list is missing."
    assert RecordingStudio::Recording.exists?(list.id)
  end

  test "edit access can view and change the list" do
    list = create_list("Reading")
    editor = create_user("editor")
    grant_access!(actor: editor, recording: @root, role: :edit, manager: @user)
    sign_in editor
    select_root(@root)

    get "/lists/#{list.id}"
    assert_response :success
    assert_select ".fp-button-group-menu__row a[href='/lists/#{list.id}/edit']", text: "Edit"
    assert_select ".fp-button-dropdown__menu a[href='/lists/#{list.id}'][data-turbo-method=delete]",
                  text: "Delete"

    get "/lists/#{list.id}/edit"
    assert_response :success

    patch "/lists/#{list.id}", params: { list: { name: "Edited", description: "Notes" } }
    assert_redirected_to "/lists"
    list.reload
    assert_equal "Edited", list.name
    assert_equal "Notes", list.recordable.description

    post "/lists/#{list.id}/items", params: { recording_id: @page.id }
    assert_redirected_to "/lists/#{list.id}"
    assert_includes RecordingStudio::Lists.items(list).map(&:id), @page.id

    delete "/lists/#{list.id}/items/#{@page.id}"
    assert_redirected_to "/lists/#{list.id}"
    refute_includes RecordingStudio::Lists.items(list).map(&:id), @page.id

    delete "/lists/#{list.id}"
    assert_redirected_to "/lists"
    refute RecordingStudio::Recording.exists?(list.id)
  end

  test "add keeps a readable recording from another workspace on the current list" do
    list = create_list("Reading")
    other_list, other_page, owner = list_in_another_root
    grant_access!(actor: @user, recording: other_list.root_recording, role: :view, manager: owner)

    post "/lists/#{list.id}/items", params: { recording_id: other_page.id, return_to: "/" }

    assert_redirected_to "/"
    follow_redirect!
    assert_includes response.body, "Added."
    assert_includes RecordingStudio::Lists.items(list, actor: @user).map(&:id), other_page.id
  end

  test "list show hides items the viewer cannot read" do
    list = create_list("Mixed")
    _other_list, other_page, owner = list_in_another_root
    RecordingStudio::Lists.add(list, @page, actor: @user)
    RecordingStudio::Lists.add(list, other_page, actor: owner)

    get "/lists/#{list.id}"

    assert_response :success
    assert_includes response.body, @page.name
    refute_includes response.body, other_page.name
  end

  test "add to list menu loads current workspace lists for a readable foreign recording" do
    list = create_list("Home Shelf")
    _other_list, other_page, owner = list_in_another_root
    grant_access!(actor: @user, recording: other_page.root_recording, role: :view, manager: owner)

    get "/lists/add_to_list_menu",
        params: { recording_id: other_page.id, sequence: 1, parent_id: @root.id, return_to: "/" },
        headers: { "Turbo-Frame" => "add-to-list-menu-frame-1-#{other_page.id}" }

    assert_response :success
    assert_includes response.body, "Home Shelf"
    assert_select "form[action=?]", "/lists/#{list.id}/items"
  end

  test "add to list menu rejects an unreadable recording" do
    _other_list, other_page = list_in_another_root

    get "/lists/add_to_list_menu",
        params: { recording_id: other_page.id, sequence: 1, parent_id: @root.id, return_to: "/" },
        headers: { "Turbo-Frame" => "add-to-list-menu-frame-1-#{other_page.id}" }

    assert_response :not_found
  end

  test "signed in add to list modal matches missing and unreadable recording ids" do
    _other_list, other_page = list_in_another_root
    missing_id = "missing-#{SecureRandom.hex(8)}"

    get "/lists/add_to_list_modal",
        params: { recording_id: missing_id, sequence: 1, sign_in_url: "/users/sign_in" },
        headers: { "Turbo-Frame" => "add-to-list-modal-frame-1-#{missing_id}" }

    assert_response :not_found
    missing_body = response.body

    get_add_to_list_modal(other_page, sequence: 1, sign_in_url: "/users/sign_in")

    assert_response :not_found
    assert_equal missing_body, response.body
    refute_includes response.body, "You can't add that."
  end

  test "create list matches missing and unreadable recording ids" do
    _other_list, other_page = list_in_another_root
    missing_id = "missing-#{SecureRandom.hex(8)}"
    missing_message = RecordingStudio::Lists::MissingTarget.new.message

    post "/lists", params: {
      list: { name: "Probe Missing Html" },
      idempotency_key: "create-missing-html-#{SecureRandom.hex(4)}",
      recording_id: missing_id,
      return_to: "/"
    }

    assert_redirected_to "/"
    assert_equal missing_message, flash[:alert]
    refute_includes flash[:alert].to_s, "You can't add that."
    missing_html_status = response.status
    missing_html_alert = flash[:alert]

    post "/lists", params: {
      list: { name: "Probe Unreadable Html" },
      idempotency_key: "create-unreadable-html-#{SecureRandom.hex(4)}",
      recording_id: other_page.id,
      return_to: "/"
    }

    assert_equal missing_html_status, response.status
    assert_redirected_to "/"
    assert_equal missing_html_alert, flash[:alert]
    follow_redirect!
    assert_includes response.body, missing_message
    refute_includes response.body, "You can't add that."

    post "/lists",
         params: {
           list: { name: "Probe Missing Json" },
           idempotency_key: "create-missing-json-#{SecureRandom.hex(4)}",
           recording_id: missing_id
         },
         headers: { "X-Lists-Menu" => "1" }

    assert_response :unprocessable_entity
    missing_json = JSON.parse(response.body)
    assert_equal missing_message, missing_json["error"]
    refute_includes response.body, "You can't add that."
    missing_json_status = response.status

    post "/lists",
         params: {
           list: { name: "Probe Unreadable Json" },
           idempotency_key: "create-unreadable-json-#{SecureRandom.hex(4)}",
           recording_id: other_page.id
         },
         headers: { "X-Lists-Menu" => "1" }

    assert_equal missing_json_status, response.status
    assert_response :unprocessable_entity
    unreadable_json = JSON.parse(response.body)
    assert_equal missing_json, unreadable_json
    refute_includes response.body, "You can't add that."
  end

  test "signed in add item matches missing and unreadable recording ids" do
    list = create_list("Probe Shelf")
    _other_list, other_page = list_in_another_root
    missing_id = "missing-#{SecureRandom.hex(8)}"

    post "/lists/#{list.id}/items", params: { recording_id: missing_id, return_to: "/" }

    assert_redirected_to "/"
    follow_redirect!
    assert_includes response.body, "Pick something to add."
    refute_includes response.body, "You can't add that."
    missing_alert = flash[:alert]

    post "/lists/#{list.id}/items", params: { recording_id: other_page.id, return_to: "/" }

    assert_redirected_to "/"
    assert_equal missing_alert, flash[:alert]
    follow_redirect!
    assert_includes response.body, "Pick something to add."
    refute_includes response.body, "You can't add that."
    refute_includes RecordingStudio::Lists.items(list).map(&:id), other_page.id
  end

  test "modal heart html is identical for anonymous and signed-in viewers" do
    get "/"
    view = @controller.view_context
    Current.actor = @user
    signed_in = view.recording_studio_add_to_list(
      @page,
      presentation: :modal,
      sign_in_url: "/users/sign_in",
      icon: "heart",
      icon_only: true,
      round: true
    )
    view.instance_variable_set(:@recording_studio_add_to_list_sequence, 0)
    Current.actor = nil
    anonymous = view.recording_studio_add_to_list(
      @page,
      presentation: :modal,
      sign_in_url: "/users/sign_in",
      icon: "heart",
      icon_only: true,
      round: true
    )

    assert_equal signed_in, anonymous
    refute_match(/<turbo-frame[^>]*\ssrc=/, signed_in)
    assert_includes signed_in, "add-to-list-modal-1-#{@page.id}"
    assert_includes signed_in, "add-to-list-modal-frame-1-#{@page.id}"
    assert_includes signed_in, "fp-skeleton"
    assert_includes signed_in, "data-modal-id"
    refute_includes signed_in, "Sign in"
  end

  test "two modal hearts use unique modal and frame ids" do
    get "/"
    view = @controller.view_context
    first = view.recording_studio_add_to_list(@page, presentation: :modal, sign_in_url: "/users/sign_in")
    second = view.recording_studio_add_to_list(@page, presentation: :modal, sign_in_url: "/users/sign_in")

    refute_equal first, second
    assert_includes first, "add-to-list-modal-1-#{@page.id}"
    assert_includes second, "add-to-list-modal-2-#{@page.id}"
  end

  test "modal signed in lists the current workspace and signed out offers sign in" do
    list = create_list("Heart Shelf")
    other_list, other_page, owner = list_in_another_root
    grant_access!(actor: @user, recording: other_page.root_recording, role: :view, manager: owner)

    get_add_to_list_modal(other_page, sequence: 1, sign_in_url: "/users/sign_in")

    assert_response :success
    assert_select "turbo-frame#add-to-list-modal-frame-1-#{other_page.id}"
    assert_includes response.body, "Heart Shelf"
    refute_includes response.body, other_list.name
    assert_select "form[action=?]", "/lists/#{list.id}/items"
    assert_select "a[href='/users/sign_in']", count: 0

    sign_out @user
    Current.actor = nil
    get_add_to_list_modal(@page, sequence: 1, sign_in_url: "/users/sign_in")

    assert_response :success
    assert_includes response.body, "Sign in to save this."
    assert_select "a[href='/users/sign_in'][target=_blank][rel='noopener noreferrer']", text: "Sign in"
    refute_includes response.body, "Heart Shelf"
    assert_select "a", text: "List", count: 0
  end

  test "modal signed out without a sign in url has no broken button" do
    sign_out @user
    Current.actor = nil
    get_add_to_list_modal(@page, sequence: 1, sign_in_url: "javascript:alert(1)")

    assert_response :success
    assert_includes response.body, "Sign in from your workspace, then try again."
    assert_select "a", text: "Sign in", count: 0
    assert_select "a", text: "List", count: 0
  end

  test "modal signed out keeps a same-host sign in url and drops an external host" do
    sign_out @user
    Current.actor = nil
    host = "www.example.com"

    get_add_to_list_modal(@page, sequence: 1, sign_in_url: "/sign-in", host: host)

    assert_response :success
    assert_select "a[href='/sign-in'][target=_blank][rel='noopener noreferrer']", text: "Sign in"

    get_add_to_list_modal(@page, sequence: 1, sign_in_url: "https://#{host}/sign-in", host: host)

    assert_response :success
    assert_select "a[href=?][target=_blank][rel='noopener noreferrer']", "https://#{host}/sign-in", text: "Sign in"

    get_add_to_list_modal(@page, sequence: 1, sign_in_url: "https://evil.example/phish", host: host)

    assert_response :success
    assert_includes response.body, "Sign in from your workspace, then try again."
    assert_select "a", text: "Sign in", count: 0
  end

  test "modal signed out does not probe recording ids" do
    sign_out @user
    Current.actor = nil
    missing_id = "missing-#{SecureRandom.hex(8)}"

    get "/lists/add_to_list_modal",
        params: { recording_id: missing_id, sequence: 1, sign_in_url: "/sign-in" },
        headers: { "Turbo-Frame" => "add-to-list-modal-frame-1-#{missing_id}" }

    assert_response :success
    assert_includes response.body, "Sign in to save this."
    assert_select "turbo-frame#add-to-list-modal-frame-1-#{missing_id}"
    assert_select "a", text: "List", count: 0

    get_add_to_list_modal(@page, sequence: 1, sign_in_url: "/sign-in")

    assert_response :success
    assert_includes response.body, "Sign in to save this."
    assert_select "turbo-frame#add-to-list-modal-frame-1-#{@page.id}"
    assert_select "a", text: "List", count: 0
  end

  test "modal signed in without workspace edit does not offer a new list" do
    viewer = create_user("modal-viewer")
    grant_access!(actor: viewer, recording: @root, role: :view, manager: @user)
    sign_in viewer
    select_root(@root)

    get_add_to_list_modal(@page, sequence: 1, sign_in_url: "/users/sign_in")

    assert_response :success
    assert_includes response.body, "Open a workspace you can edit, then try again."
    assert_select "a", text: "List", count: 0
  end

  test "add to list menu only names lists the actor can edit" do
    visible = create_list("Visible Shelf")
    hidden = create_list("Hidden Shelf")
    viewer = create_user("menu-viewer")
    editor = create_user("menu-editor")
    grant_access!(actor: viewer, recording: @root, role: :view, manager: @user)
    grant_access!(actor: editor, recording: @root, role: :edit, manager: @user)

    sign_in viewer
    select_root(@root)
    get "/"

    assert_response :success
    refute_includes response.body, "Visible Shelf"
    refute_includes response.body, "Hidden Shelf"
    get_add_to_list_menu(@page, sequence: 1)
    assert_response :success
    refute_includes response.body, "Visible Shelf"
    refute_includes response.body, "Hidden Shelf"

    sign_in editor
    select_root(@root)
    get "/"

    assert_response :success
    refute_includes response.body, "Visible Shelf"
    refute_includes response.body, hidden.name
    get_add_to_list_menu(@page, sequence: 1)
    assert_response :success
    assert_includes response.body, "Visible Shelf"
    assert_includes response.body, hidden.name
    assert_select "form[action=?]", "/lists/#{visible.id}/items"
  end

  private

  def with_layouts(lists:, core:)
    previous_lists = RecordingStudioLists.configuration.layout
    previous_core = RecordingStudio.configuration.layout
    RecordingStudioLists.configuration.layout = lists
    RecordingStudio.configuration.layout = core
    yield
  ensure
    RecordingStudioLists.configuration.layout = previous_lists
    RecordingStudio.configuration.layout = previous_core
  end

  def create_user(label)
    User.create!(
      email: "#{label}-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
  end

  def grant_owner_access!(actor:, recording:)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  end

  def grant_access!(actor:, recording:, role:, manager:)
    result = RecordingStudioAccessible.grant_access(
      recording: recording,
      actor: actor,
      role: role,
      manager_actor: manager
    )
    raise result.error if result.failure?
  end

  def select_root(root)
    patch "/recording_studio_root_switchable/v1/root_switch", params: {
      scope: "all_workspaces",
      root_switch: { root_recording_id: root.id, return_to: "/" }
    }
    follow_redirect!
  end

  def assert_modal_screen(frame, title:)
    assert_select "turbo-frame##{frame}" do
      assert_select "[data-fp-screen][data-title=?]", title
    end
    assert_select "nav.flat-pack-page-nav", count: 0
    assert_select "h1", count: 0
    refute_includes response.body, "data-recording-studio-default-layout"
  end

  def assert_modal_flash(frame, text)
    assert_select "turbo-frame##{frame} [role=alert]", text: text
  end

  def create_list(name)
    RecordingStudio::Lists.create(parent: @root, name: name, actor: @user)
  end

  def first_paint_list_forms
    css_select("form[id^='add-to-list-']").reject { |form| form.ancestors("template").any? }
  end

  def get_add_to_list_menu(recording, sequence:, return_to: "/")
    frame = "add-to-list-menu-frame-#{sequence}-#{recording.id}"
    get "/lists/add_to_list_menu",
        params: {
          recording_id: recording.id,
          sequence: sequence,
          parent_id: @root.id,
          return_to: return_to
        },
        headers: { "Turbo-Frame" => frame }
  end

  def get_add_to_list_modal(recording, sequence:, return_to: "/", sign_in_url: nil, host: nil)
    frame = "add-to-list-modal-frame-#{sequence}-#{recording.id}"
    params = {
      recording_id: recording.id,
      sequence: sequence,
      return_to: return_to
    }
    params[:sign_in_url] = sign_in_url if sign_in_url
    headers = { "Turbo-Frame" => frame }
    headers["Host"] = host if host
    get "/lists/add_to_list_modal", params: params, headers: headers
  end

  def list_in_another_root
    owner = create_user("foreign-owner")
    other = Workspace.create!(name: "Other Lists #{SecureRandom.hex(4)}")
    other_root = RecordingStudio.create_root_recording!(other, actor: owner)
    grant_owner_access!(actor: owner, recording: other_root)
    other_page = RecordingStudio.record!(
      action: "created",
      recordable: Page.new(title: "Foreign #{SecureRandom.hex(4)}"),
      root_recording: other_root,
      parent_recording: other_root,
      actor: owner
    ).recording
    other_list = RecordingStudio::Lists.create(
      parent: other_root,
      name: "Foreign Shelf #{SecureRandom.hex(4)}",
      actor: owner
    )
    [other_list, other_page, owner]
  end

  def with_appended_routes(definition)
    routes = Rails.application.routes
    routes.disable_clear_and_finalize = true
    routes.draw(&definition)
    yield
  ensure
    Rails.application.reload_routes!
  end

  def assert_create_list_waits_for_edits
    assert_select "form[data-controller='flat-pack--unsaved-changes']" do
      assert_select "button[type=submit][data-fp-style=default][data-flat-pack--unsaved-changes-target=submit]",
                    text: "Create list",
                    count: 1
    end
  end

  def card_with_visible_frame
    "div.fp-card.border[class*='[background:var(--card-background-default)]']" \
      "[class*='rounded-[var(--card-radius)]'][class*='border-[var(--card-border-color)]']"
  end

  def assert_flatpack_list_has_no_row_gap(list)
    class_name = list["class"].to_s
    refute_includes class_name, "!space-y-0"
    refute_match(/(?:^|\s)gap-(?:1|3)(?:\s|$)/, class_name)
    refute_match(/(?:^|\s)gap-y-(?:1|3)(?:\s|$)/, class_name)
  end

  def refute_theme_border_width
    assert_select "div.fp-card" do |cards|
      assert_operator cards.length, :>, 0
      cards.each do |card|
        refute_includes card["class"], "border-[length:var(--card-border-width)]"
      end
    end
  end

  def assert_heroicon(scope, name)
    expected = heroicon_drawing(name)
    svg = css_select(scope, "svg").find { |node| icon_drawing(node) == expected }
    assert svg, "expected a #{name} icon"
    svg
  end

  def heroicon_drawing(name)
    @heroicon_drawings ||= {}
    @heroicon_drawings[name] ||= begin
      html = FlatPack::Shared::IconComponent.new(name: name, size: :sm).render_in(heroicon_view)
      icon_drawing(Nokogiri::HTML.fragment(html).at_css("svg"))
    end
  end

  def icon_drawing(svg)
    svg.element_children.map { |child| child.to_html.gsub(/\s+/, "") }.join
  end

  def heroicon_view
    return @heroicon_view if defined?(@heroicon_view)

    controller = ActionController::Base.new
    controller.request = ActionDispatch::TestRequest.create
    @heroicon_view = controller.view_context
  end

  def sql_during
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      next if payload[:name] == "SCHEMA" || payload[:cached]

      queries << payload[:sql].to_s
    end
    yield
    queries
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end
end
