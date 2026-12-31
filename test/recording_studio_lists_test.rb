# frozen_string_literal: true

require "test_helper"

class RecordingStudioListsTest < Minitest::Test
  def test_version_matches_release
    RecordingStudioLists.send(:remove_const, :VERSION)
    load File.expand_path("../lib/recording_studio_lists/version.rb", __dir__)

    assert_equal "0.26.0", ::RecordingStudioLists::VERSION
  end

  def test_engine_exists
    assert_kind_of Class, ::RecordingStudioLists::Engine
  end

  def test_application_controller_falls_back_when_the_host_has_none
    had_layout = false
    original = nil
    require "action_controller"
    refute defined?(::ApplicationController)

    base = ActionController::Base
    had_layout = base.respond_to?(:recording_studio_layout)
    original = base.method(:recording_studio_layout) if had_layout
    base.define_singleton_method(:recording_studio_layout) { |*, &block| block }

    load File.expand_path("../app/controllers/recording_studio_lists/application_controller.rb", __dir__)

    assert_equal base, RecordingStudioLists::ApplicationController.superclass
    assert_equal base, RecordingStudioLists.host_application_controller
  ensure
    if defined?(ActionController::Base)
      if had_layout
        ActionController::Base.define_singleton_method(:recording_studio_layout, original)
      elsif ActionController::Base.respond_to?(:recording_studio_layout)
        ActionController::Base.singleton_class.remove_method(:recording_studio_layout)
      end
    end
  end

  def test_gemspec_requires_recording_studio_core_7
    gemspec = File.read(File.expand_path("../recording_studio_lists.gemspec", __dir__))

    assert_includes gemspec, 'spec.add_dependency "recording_studio", ">= 7.0", "< 8.0"'
    assert_includes gemspec, 'spec.add_dependency "recording_studio_accessible", ">= 0.44.0", "< 1.0"'
    assert_includes gemspec, 'spec.add_dependency "recording_studio_orderable", ">= 0.10.0", "< 1.0"'
    assert_includes gemspec, 'spec.add_dependency "flat_pack", ">= 0.3.14"'
    assert_includes gemspec, 'spec.add_dependency "recording_studio_mcp_ui", ">= 0.15.2"'
    refute_includes gemspec, "recording_studio_admin"
  end

  def test_admin_section_registers_only_when_admin_is_loaded
    entry = File.read(File.expand_path("../lib/recording_studio_lists.rb", __dir__))
    engine = File.read(File.expand_path("../lib/recording_studio_lists/engine.rb", __dir__))

    refute_includes entry, 'require "recording_studio_admin"'
    refute_includes entry, 'require "recording_studio_lists/admin"'
    assert_includes engine, "next unless defined?(::RecordingStudioAdmin)"
    assert_includes engine, "McpUi.register!"
    mcp_ui = File.read(File.expand_path("../lib/recording_studio_lists/mcp_ui.rb", __dir__))
    assert_includes mcp_ui, "return unless defined?(::RecordingStudio::MCP_UI)"
    assert_includes mcp_ui, "RecordingStudio::MCP_UI.register_controller"
    assert_includes engine, 'require "recording_studio_lists/admin"'
    assert_includes engine, "RecordingStudioLists::Admin.register!"
  end

  def test_sources_do_not_keep_the_removed_icon_controller
    root = File.expand_path("..", __dir__)
    paths = Dir.glob(File.join(root, "{app,lib}", "**", "*.{rb,erb,js}"))
    paths << File.join(root, "test", "dummy", "config", "importmap.rb")
    offenders = paths.select do |path|
      source = File.read(path)
      source.include?("flat-pack--icon") || source.include?("icon-name-value") || source.include?("heroicons")
    end

    assert_empty(offenders.map { |path| path.delete_prefix("#{root}/") })
  end

  def test_gemspec_excludes_cursor_config
    spec = Gem::Specification.load(File.expand_path("../recording_studio_lists.gemspec", __dir__))
    cursor_files = spec.files.select { |path| path == ".cursor" || path.split("/").include?(".cursor") }

    assert_empty cursor_files, "gemspec must not package .cursor/ (got #{cursor_files.inspect})"
  end

  def test_cursor_environment_is_repo_managed_without_snapshot
    path = File.expand_path("../.cursor/environment.json", __dir__)
    json = JSON.parse(File.read(path))

    assert_equal "recording-studio-gem-template", json["name"]
    assert_equal ".cursor/install.sh", json["install"]
    assert_equal ".cursor/start.sh", json["start"]
    refute json.key?("snapshot"), "snapshot pins a Personal build and skips install"
    refute json.key?("agentCanUpdateSnapshot")
  end

  def test_cursor_install_still_fetches_skills
    install_script = File.read(File.expand_path("../.cursor/install.sh", __dir__))

    assert_includes install_script, "fetch-skills.sh"
  end

  def test_dummy_gemfile_pins_verified_github_tags
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))

    refute_includes gemfile, "widen_recording_studio_requirement"
    refute_includes root_gemfile, "widen_recording_studio_requirement"

    [
      [gemfile, "recording_studio", "~> 7.8", "RecordingStudio", "v7.17.0"],
      [root_gemfile, "recording_studio", "~> 7.8", "RecordingStudio", "v7.17.0"],
      [gemfile, "recording_studio_orderable", "~> 0.12", "RecordingStudio_orderable", "v0.13.0"],
      [root_gemfile, "recording_studio_orderable", "~> 0.12", "RecordingStudio_orderable", "v0.13.0"],
      [gemfile, "recording_studio_accessible", "~> 0.71", "RecordingStudio_accessible", "v0.71.0"],
      [root_gemfile, "recording_studio_accessible", "~> 0.71", "RecordingStudio_accessible", "v0.71.0"],
      [root_gemfile, "recording_studio_trashable", "~> 1.3", "RecordingStudio_trashable", "v1.4.0"],
      [root_gemfile, "recording_studio_metrics", "~> 0.11", "RecordingStudio_metrics", "v0.12.0"],
      [gemfile, "recording_studio_trashable", "~> 1.3", "RecordingStudio_trashable", "v1.4.0"],
      [gemfile, "recording_studio_root_switchable", "~> 0.23", "RecordingStudio_root_switchable", "v0.23.0"],
      [gemfile, "recording_studio_metrics", "~> 0.11", "RecordingStudio_metrics", "v0.12.0"],
      [gemfile, "recording_studio_cache", "~> 0.11", "RecordingStudio_cache", "v0.11.0"],
      [gemfile, "recording_studio_api", "~> 1.33", "RecordingStudio_api", "v1.33.0"],
      [root_gemfile, "recording_studio_api", "~> 1.33", "RecordingStudio_api", "v1.33.0"],
      [gemfile, "recording_studio_admin", "~> 2.34", "RecordingStudio_admin", "v2.34.1"],
      [root_gemfile, "recording_studio_admin", "~> 2.34", "RecordingStudio_admin", "v2.34.1"],
      [gemfile, "recording_studio_logs", "~> 0.10", "RecordingStudio_logs", "v0.10.0"],
      [root_gemfile, "recording_studio_logs", "~> 0.10", "RecordingStudio_logs", "v0.10.0"],
      [gemfile, "recording_studio_moveable", "~> 6.1", "RecordingStudio_moveable", "v6.2.0"],
      [root_gemfile, "recording_studio_moveable", "~> 6.1", "RecordingStudio_moveable", "v6.2.0"],
      [gemfile, "recording_studio_icons", "~> 0.6", "RecordingStudio_icons", "v0.6.0"],
      [root_gemfile, "recording_studio_icons", "~> 0.6", "RecordingStudio_icons", "v0.6.0"],
      [gemfile, "flat_pack", "~> 0.5", "flatpack", "v0.5.42"],
      [root_gemfile, "flat_pack", "~> 0.5", "flatpack", "v0.5.42"]
    ].each do |source, name, requirement, repo, tag|
      line = %(gem "#{name}", "#{requirement}", github: "bowerbird-app/#{repo}", tag: "#{tag}")
      assert_includes source, line
    end
    [
      [gemfile, "recording_studio_mcp_ui"],
      [root_gemfile, "recording_studio_mcp_ui"]
    ].each do |source, name|
      assert_includes source, %(gem "#{name}", "~> 0.15")
      assert_includes source, 'github: "bowerbird-app/RecordingStudio_MCP_UI"'
      assert_includes source, 'tag: "v0.16.0"'
      refute_includes source, 'ref: "bd903f4d3bacb1b1fec957acb984a8bcf9b7527b"'
      refute_includes source, 'tag: "v0.14.0"'
    end
    assert_includes gemfile, 'gem "view_component", "~> 4.19"'
    assert_includes root_gemfile, 'gem "view_component", "~> 4.19"'
    assert_includes gemfile, 'gem "minitest", ">= 5.26", "< 6"'
    assert_includes root_gemfile, 'gem "minitest", ">= 5.26", "< 6"'
    refute_includes gemfile, "recording_studio/v3.0.0"
    refute_includes gemfile, 'tag: "v0.1.133"'
    refute_includes gemfile, 'github: "bowerbird-app/RecordingStudio_accessible", tag: "v0.6.0"'
    refute_includes gemfile, 'tag: "0.3.1"'
  end

  def test_dummy_schema_uses_orderable_position_not_list_item_position
    schema = File.read(File.expand_path("dummy/db/schema.rb", __dir__))

    assert_includes schema, 't.integer "recording_studio_orderable_position"'
    refute_includes schema, "recording_studio_list_items_position_check"

    list_items = schema[/create_table "recording_studio_list_items".*?end/m]
    refute_nil list_items
    refute_includes list_items, 't.integer "position"'
  end

  def test_dummy_schema_includes_accessible_depends_on_recording_id
    schema = File.read(File.expand_path("dummy/db/schema.rb", __dir__))
    migration = File.read(
      File.expand_path(
        "dummy/db/migrate/20260911024811_add_depends_on_recording_id_to_recording_studio_accesses.rb",
        __dir__
      )
    )

    assert_includes schema, 't.uuid "depends_on_recording_id"'
    assert_includes schema, "index_recording_studio_accesses_on_depends_on_recording_id"
    assert_includes migration, "add_column :recording_studio_accesses, :depends_on_recording_id, :uuid"
  end

  def test_dummy_schema_includes_accessible_invitations_and_string_roles
    schema = File.read(File.expand_path("dummy/db/schema.rb", __dir__))
    invitations = File.read(
      File.expand_path(
        "dummy/db/migrate/20261009101453_create_recording_studio_access_invitations.rb",
        __dir__
      )
    )
    role_string = File.read(
      File.expand_path(
        "dummy/db/migrate/20261009101454_change_recording_studio_accesses_role_to_string.rb",
        __dir__
      )
    )

    assert_includes schema, 'create_table "recording_studio_access_invitations"'
    assert_includes schema, 't.string "role", default: "view", null: false'
    assert_includes invitations, "create_table :recording_studio_access_invitations"
    assert_includes role_string, "change_column :recording_studio_accesses, :role, :string"
  end

  def test_dummy_schema_includes_accessible_audience_tables
    schema = File.read(File.expand_path("dummy/db/schema.rb", __dir__))
    constraints = File.read(
      File.expand_path(
        "dummy/db/migrate/20261012044344_create_recording_studio_access_constraints.rb",
        __dir__
      )
    )
    rules = File.read(
      File.expand_path(
        "dummy/db/migrate/20261012044345_create_recording_studio_access_rules.rb",
        __dir__
      )
    )

    assert_includes schema, 'create_table "recording_studio_access_constraints"'
    assert_includes schema, 'create_table "recording_studio_access_rules"'
    assert_includes schema, 'create_table "recording_studio_access_requests"'
    assert_includes schema, 'create_table "recording_studio_access_request_intents"'
    assert_includes constraints, "create_table :recording_studio_access_constraints"
    assert_includes rules, "create_table :recording_studio_access_rules"
  end

  def test_list_screens_authorize_through_accessible_controller_auth
    controller = File.read(File.expand_path("../app/controllers/recording_studio_lists/lists_controller.rb", __dir__))
    access = File.read(File.expand_path("../app/controllers/concerns/recording_studio_lists/list_access.rb", __dir__))
    lists = File.read(File.expand_path("../lib/recording_studio_lists/accessible_lists.rb", __dir__))
    helper = File.read(File.expand_path("../app/helpers/recording_studio_lists/add_to_list_helper.rb", __dir__))
    helper_access = File.read(
      File.expand_path("../app/helpers/recording_studio_lists/add_to_list_access.rb", __dir__)
    )

    assert_includes controller, "include ListAccess"
    refute_includes controller, "Metrics/ClassLength"
    refute_includes controller, "require_parent_edit!"
    refute_includes controller.split("class ListsController").first, "def list_in_current_root"
    refute_includes controller.split("class ListsController").first, "def list_access?"
    assert_includes controller, "def revise_submitted_list"
    assert_includes controller, "def build_list"
    assert_includes controller, "def parent_recording"
    assert_includes controller, "def list_params"
    assert_includes controller, "def assign_add_context"
    assert_includes controller, "def attach_recording"
    assert_includes controller, "def current_actor"
    assert_includes controller, "Current.actor if defined?(Current)"
    refute_includes controller, "lists_actor"
    refute_includes access, "def revise_submitted_list"
    refute_includes access, "def build_list"
    refute_includes access, "def parent_recording"
    refute_includes access, "def list_params"
    refute_includes access, "def assign_add_context"
    refute_includes access, "def attach_recording"
    refute_includes access, "def current_actor"
    refute_includes access, "lists_actor"
    assert_includes access, "include RecordingStudioAccessible::ControllerAuth"
    assert_includes access, "authorize_recording!"
    assert_includes access, "actor: current_actor"
    assert_includes access, "before_action :require_parent_edit!, only: %i[new create]"
    assert_includes access, "rescue_from RecordingStudio::Lists::ParentNotAllowed, with: :respond_list_error"
    assert_includes access, "rescue_from RecordingStudio::Lists::InvalidList, with: :missing_list"
    assert_includes lists, "RecordingStudioAccessible.recording_ids_for"
    assert_includes helper, "include AddToListAccess"
    refute_includes helper, "Metrics/ModuleLength"
    refute_includes helper, "def add_to_list_accessible_lists"
    refute_includes helper, "def current_actor"
    refute_includes helper, "def add_to_list_actor"
    assert_includes helper, "add_to_list_accessible_lists"
    refute_includes helper, "current_user"
    refute_includes helper, "lists_actor"
    assert_includes helper, "# One lookup for every list under this parent that already holds the recording."
    assert_includes helper, "# Each keyword is a button or menu setting on the public helper."
    assert_includes helper_access, "def add_to_list_accessible_lists"
    assert_includes helper_access, "AccessibleLists.for"
    assert_includes helper_access, "actor: add_to_list_actor"
    assert_includes helper_access, "def add_to_list_actor"
    assert_includes helper_access, "Current.actor if defined?(Current)"
    refute_includes helper_access, "def current_actor"
    refute_includes helper_access, "current_user"
    refute_includes helper_access, "lists_actor"
  end

  def test_template_does_not_ship_copied_core_hooks_or_base_service
    refute File.exist?(File.expand_path("../lib/recording_studio_lists/hooks.rb", __dir__))
    refute File.exist?(File.expand_path("../lib/recording_studio_lists/services/base_service.rb", __dir__))
    refute File.exist?(File.expand_path("../lib/recording_studio_lists/services/example_service.rb", __dir__))
  end

  def test_example_capability_wraps_include_for_and_is_not_enabled_globally
    source = File.read(File.expand_path("../lib/recording_studio_lists/capabilities/example.rb", __dir__))

    assert_includes source, "def self.to(**)"
    assert_includes source, "RecordingStudio::Capabilities.include_for(:example, **)"
    refute_includes source, "enable_capability"
    refute_includes source, "set_capability_options"
    refute RecordingStudio.capability_enabled?(:example, for: "Folder")
    refute RecordingStudio.capability_enabled?(:example, for: "Page")
    assert_empty RecordingStudio.configuration.enabled_recordable_types_for(:example)
  end

  def test_dummy_app_uses_recording_studio_default_layout
    application_controller_path = File.expand_path("dummy/app/controllers/application_controller.rb", __dir__)
    controller_source = File.read(application_controller_path)

    refute_includes controller_source, "UsesDefaultLayout"
    assert_includes controller_source, '"recording_studio/default_layout"'
    assert_includes controller_source, "devise_controller? ? \"application\""
    refute_includes controller_source, "flat_pack_sidebar"
    refute File.exist?(File.expand_path("dummy/app/views/layouts/flat_pack_sidebar.html.erb", __dir__))
    refute File.exist?(File.expand_path("dummy/app/views/layouts/flat_pack/_sidebar.html.erb", __dir__))

    layout_head = File.read(File.expand_path("dummy/app/views/recording_studio/_default_layout_head.html.erb", __dir__))
    assert_includes layout_head, 'stylesheet_link_tag "flat_pack/application"'
  end

  def test_dummy_login_layout_keeps_flatpack_assets_without_tight_main_offset
    application_layout = File.read(File.expand_path("dummy/app/views/layouts/application.html.erb", __dir__))

    assert_includes application_layout, '<html data-theme="rounded">'
    assert_includes application_layout, 'stylesheet_link_tag "flat_pack/variables"'
    assert_includes application_layout, 'stylesheet_link_tag "flat_pack/application"'
    assert_includes application_layout, "javascript_importmap_tags"
    assert_includes application_layout, "min-h-screen"
    refute_includes application_layout, "mt-28"
    refute_includes application_layout, "flat_pack_sidebar"
  end

  def test_dummy_tailwind_keeps_flatpack_theme_selection_in_flatpack
    tailwind_source = File.read(File.expand_path("dummy/app/assets/tailwind/application.css", __dir__))

    [
      "../../../vendor/bundle/**/bundler/gems/flatpack-*/app/components",
      "../../../vendor/bundle/**/bundler/gems/flatpack-*/app/helpers",
      "../../../vendor/bundle/**/bundler/gems/RecordingStudio-*/app/views",
      "../../../vendor/bundle/**/bundler/gems/RecordingStudio-*/app/helpers",
      "../../../vendor/bundle/**/bundler/gems/RecordingStudio-*/app/components",
      "../../../../../vendor/bundle/**/bundler/gems/flatpack-*/app/components",
      "../../../../../vendor/bundle/**/bundler/gems/flatpack-*/app/helpers",
      "../../../../../vendor/bundle/**/bundler/gems/RecordingStudio-*/app/views",
      "../../../../../vendor/bundle/**/bundler/gems/RecordingStudio-*/app/helpers",
      "../../../../../vendor/bundle/**/bundler/gems/RecordingStudio-*/app/components",
      "../../../../../../usr/local/bundle/ruby/**/bundler/gems/flatpack-*/app/components",
      "../../../../../../usr/local/bundle/ruby/**/bundler/gems/flatpack-*/app/helpers",
      "../../../../../../usr/local/bundle/ruby/**/bundler/gems/RecordingStudio-*/app/views",
      "../../../../../../usr/local/bundle/ruby/**/bundler/gems/RecordingStudio-*/app/helpers",
      "../../../../../../usr/local/bundle/ruby/**/bundler/gems/RecordingStudio-*/app/components",
      "../../../../../../usr/local/lib/ruby/gems/**/bundler/gems/flatpack-*/app/components",
      "../../../../../../usr/local/lib/ruby/gems/**/bundler/gems/flatpack-*/app/helpers",
      "../../../../../../usr/local/lib/ruby/gems/**/bundler/gems/RecordingStudio-*/app/views",
      "../../../../../../usr/local/lib/ruby/gems/**/bundler/gems/RecordingStudio-*/app/helpers",
      "../../../../../../usr/local/lib/ruby/gems/**/bundler/gems/RecordingStudio-*/app/components"
    ].each do |source|
      assert_includes tailwind_source, source
    end
    refute_includes tailwind_source, "@theme"
    refute_includes tailwind_source, ":root {"
    refute_includes tailwind_source, "--color-fp-primary"

    built = File.read(File.expand_path("dummy/app/assets/builds/tailwind.css", __dir__))
    assert_includes built, ".\\[background\\:var\\(--card-background-default\\)\\]"
    assert_includes built, ".border-\\[var\\(--card-border-color\\)\\]"
    assert_includes built, ".p-\\[var\\(--card-padding-md\\)\\]"
    assert_includes built, ".rounded-\\[var\\(--card-radius\\)\\]"
  end

  def test_recording_studio_keeps_strict_recordable_declarations_enabled
    initializer_path = File.expand_path("dummy/config/initializers/recording_studio.rb", __dir__)
    initializer_source = File.read(initializer_path)

    assert_includes initializer_source, "config.require_recordable_declarations = true"
    assert_includes initializer_source, "config.authorize_write = ->(actor:, **) { actor.present? }"
    refute_includes initializer_source, "allow_unauthorized_writes"
    expected = [
      'config.recordable_types = ["Workspace", "Folder", "Page", ',
      '"RecordingStudio::Lists::List", "RecordingStudio::Lists::ListItem"]'
    ].join
    assert_includes initializer_source, expected
    assert_includes initializer_source, "RecordingStudioApi::ApiClient"
    assert_includes initializer_source, "if RecordingStudioApi.configuration.admin_root_recordable_type_names.present?"
    assert_includes initializer_source, 'config.recordable_types << "RecordingStudioApi::AdminApi"'
    refute_includes initializer_source, "config.include_children"
    refute_includes initializer_source, "config.features."
    refute_includes initializer_source, "v3"
  end

  def test_dummy_accessible_admin_root_is_studio_workspace
    initializer = File.read(File.expand_path("dummy/config/initializers/recording_studio_accessible.rb", __dir__))

    assert_includes initializer, "config.admin_root_resolver = lambda do"
    assert_includes initializer, 'Workspace.find_by(name: "Studio Workspace")'
    assert_includes initializer, "RecordingStudio.root_recording_for(workspace)"
  end

  def test_dummy_readme_explains_dummy_app_purpose
    readme_path = File.expand_path("dummy/README.md", __dir__)
    readme_source = File.read(readme_path)

    assert_includes readme_source, "This Rails app exists to validate the Recording Studio addon template"
    assert_includes readme_source, "/recording_studio"
    assert_includes readme_source, "redirects to `/`"
    refute_includes readme_source, "flat_pack_sidebar"
    refute_includes readme_source, "Accessible `:admin` grants"
  end

  def test_product_readme_explains_lists
    readme = File.read(File.expand_path("../README.md", __dir__))

    assert_includes readme, "mount RecordingStudioLists::Engine, at: \"/recording_studio_lists\""
    assert_includes readme, "enable_capability(:lists, on: Workspace)"
    assert_includes readme, "RecordingStudioAccessible.recording_ids_for"
    assert_includes readme, "authorize_recording!"
    assert_includes readme, "generate recording_studio_orderable:migrations"
    assert_includes readme, "RecordingStudio::Lists.create"
    assert_includes readme, "RecordingStudio::Lists.update"
    assert_includes readme, "RecordingStudio::Lists.add"
    assert_includes readme, "RecordingStudio::Lists.delete"
    assert_includes readme, "/recording_studio_api/api/v1/lists"
    assert_includes readme, "actions/list_add"
    assert_includes readme, "/lists"
    assert_includes readme, "/lists/new"
    assert_includes readme, "/lists/:id"
    assert_includes readme, "/lists/:id/edit"
    assert_includes readme, "recording_studio_add_to_list"
    assert_includes readme, "presentation: :modal"
    assert_includes readme, "target_readable"
    assert_includes readme, "v0.5.42"
    refute_includes readme, "GemTemplate"
    refute_includes readme, "addon template"
    refute_includes readme, "this is a template"
  end

  def test_dummy_home_page_links_to_lists
    view_path = File.expand_path("dummy/app/views/home/index.html.erb", __dir__)
    view_source = File.read(view_path)

    assert_includes view_source, 'title: "Lists"'
    assert_includes view_source, "href: recording_studio_lists.lists_path"
    assert_includes view_source, "dummy_page_nav"
    assert_includes view_source, "recording_studio_add_to_list(@featured_recording)"
    assert_includes view_source, 'icon: "heart"'
    assert_includes view_source, "icon_only: true"
    assert_includes view_source, "round: true"
    refute_includes view_source, "Template Demo"
    refute_includes view_source, "FlatPack::Card::Component"
    refute_includes view_source, "FlatPack::Breadcrumb::Component"
  end

  def test_dummy_page_nav_leaves_the_default_layout_right_slot_empty
    helper = File.read(File.expand_path("dummy/app/helpers/application_helper.rb", __dir__))

    refute_includes helper, "recording_studio_page_nav_right"
    refute_includes helper, "recording_studio_root_switch_dropdown"
    refute_includes helper, "destroy_user_session_path"
  end

  def test_dummy_does_not_shim_flatpack_page_nav_or_card
    refute File.exist?(File.expand_path("dummy/config/initializers/page_nav_close.rb", __dir__))

    rejected = %w[show_back right_slot back_label anchor_label secondary_anchor]
    screen = File.expand_path("../app/views/recording_studio_lists/lists/_screen.html.erb", __dir__)
    callers = [
      screen,
      File.expand_path("dummy/app/helpers/application_helper.rb", __dir__)
    ]
    Dir[
      File.expand_path("../app/views/recording_studio_lists/lists/{edit,new,index,show}.html.erb", __dir__)
    ].each do |path|
      assert_includes File.read(path), 'layout: "screen"', "#{path} should render the shared screen"
    end
    callers.each do |path|
      source = File.read(path)
      nav_calls = source.scan(/(?:flat_pack_page_nav|recording_studio_page_nav)\([\s\S]*?\)/)
      refute_empty nav_calls, "#{path} should call flat_pack_page_nav"
      nav_calls.each do |call|
        rejected.each do |keyword|
          refute_match(/\b#{keyword}:/, call, "#{path} must not pass #{keyword}: to PageNav")
        end
      end
    end

    card_callers = Dir[
      File.expand_path("../app/**/*.{rb,erb}", __dir__),
      File.expand_path("../lib/**/*.{rb,erb}", __dir__),
      File.expand_path("./**/*.{rb,erb}", __dir__)
    ]
    card_callers.each do |path|
      source = File.read(path)
      next unless source.include?("FlatPack::Card")

      refute_match(/FlatPack::Card::Component\.new\([^)]*\bstyle:/m, source, "#{path} Card must not pass style:")
    end
  end

  def test_index_and_show_lists_use_flatpack_spacing_none
    sources = {
      "index" => "../app/views/recording_studio_lists/lists/_index_items.html.erb",
      "show" => "../app/views/recording_studio_lists/lists/show.html.erb"
    }

    sources.each do |name, relative|
      source = File.read(File.expand_path(relative, __dir__))

      assert_includes source, "spacing: :none", "#{name} list should use Flatpack spacing"
      refute_includes source, "!space-y-0"
    end
  end

  def test_lists_implementation_does_not_name_the_dummy_root_type
    roots = [
      File.expand_path("../app", __dir__),
      File.expand_path("../lib/recording_studio", __dir__)
    ]
    offenders = roots.flat_map { |root| Dir.glob(File.join(root, "**", "*.{rb,erb}")) }.select do |path|
      File.read(path).include?("Workspace")
    end

    assert_empty offenders
  end

  def test_dummy_docs_pages_use_minimal_flatpack_documentation_components
    docs_view_paths = Dir[File.expand_path("dummy/app/views/docs/*.html.erb", __dir__)].reject do |view_path|
      File.basename(view_path).start_with?("_")
    end
    refute_empty docs_view_paths

    docs_view_paths.each do |view_path|
      view_source = File.read(view_path)

      assert_includes view_source, "dummy_page_nav"
      refute_includes view_source, "FlatPack::PageTitle::Component"
      refute_includes view_source, "FlatPack::Card::Component"
      refute_includes view_source, "FlatPack::Breadcrumb::Component"
    end

    methods_view = File.read(File.expand_path("dummy/app/views/docs/methods.html.erb", __dir__))
    assert_includes methods_view, "FlatPack::SectionTitle::Component"
    assert_includes methods_view, "FlatPack::CodeBlock::Component"

    gem_views_view = File.read(File.expand_path("dummy/app/views/docs/gem_views.html.erb", __dir__))
    assert_includes gem_views_view, "FlatPack::Table::Component"
    refute_includes gem_views_view, "FlatPack::List::Component"

    recordable_types_view = File.read(File.expand_path("dummy/app/views/docs/recordable_types.html.erb", __dir__))
    assert_includes recordable_types_view, "FlatPack::List::Component"
    refute_includes recordable_types_view, "v3 parent/root"

    recordings_tree_view = File.read(File.expand_path("dummy/app/views/docs/recordings_tree.html.erb", __dir__))
    assert_includes recordings_tree_view, "FlatPack::Tree::Component"
    refute_includes recordings_tree_view, "Current structure"
    refute_includes recordings_tree_view, "This tree is generated from RecordingStudio::Recording records"
  end

  def test_dummy_recordings_tree_view_omits_structure_section_copy
    recordings_tree_view = File.read(File.expand_path("dummy/app/views/docs/recordings_tree.html.erb", __dir__))

    assert_includes recordings_tree_view, 'title: "Recordings tree"'
    assert_includes recordings_tree_view, "FlatPack::Tree::Component"
    recording_tree_partial = File.read(File.expand_path("dummy/app/views/docs/_recording_tree_node.html.erb", __dir__))
    assert_includes recording_tree_partial, "parent_builder.node"
    refute_includes recordings_tree_view, "Current structure"
    refute_includes recordings_tree_view, "This tree is generated from RecordingStudio::Recording records"
  end

  def test_engine_does_not_ship_a_home_view
    view_path = File.expand_path("../app/views/recording_studio_lists/home/index.html.erb", __dir__)

    refute File.exist?(view_path)
  end
end
