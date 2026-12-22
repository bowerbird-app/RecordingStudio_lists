# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class AdminListsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  LIST_TYPE = "RecordingStudio::Lists::List"
  ITEM_TYPE = "RecordingStudio::Lists::ListItem"

  setup do
    @admin = User.create!(
      email: "lists-admin-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    workspace = Workspace.find_or_create_by!(name: "Studio Workspace")
    @admin_root = RecordingStudio.root_recording_for(workspace) ||
                  RecordingStudio.create_root_recording!(workspace, actor: @admin)
    @seeder = User.create!(
      email: "lists-admin-seeder-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: @admin_root, actor: @seeder)
    raise result.error if result.failure?
    @page = record_page("Listed page")
    @inside = RecordingStudio::Lists.create(parent: @admin_root, name: "Inside #{SecureRandom.hex(4)}", actor: @admin)
    @outside = RecordingStudio::Lists.create(parent: @admin_root, name: "Outside #{SecureRandom.hex(4)}", actor: @admin)
    @outside.update_columns(created_at: 40.days.ago.change(hour: 12), updated_at: 40.days.ago.change(hour: 12))
    RecordingStudio::Lists.add(@inside, @page, actor: @seeder)
  end

  test "a signed-in user without site access gets 403" do
    sign_in @admin

    [
      "/admin/sections/lists",
      "/admin/screens/list_activity",
      "/admin/screens/list_activity/chart",
      "/admin/sections/lists/widgets/widgets.lists.total",
      "/admin/screens/list_activity/widgets/widgets.lists.created_in_range"
    ].each do |path|
      get path
      assert_response :forbidden, path
    end
  end

  test "the lists section renders site totals for a site admin" do
    sign_in_as_site_admin

    get "/admin/sections/lists"

    assert_response :success
    assert_includes response.body, "Lists"
    assert_includes response.body, "Saved collections across the site."
    assert_select "a[href='/admin/screens/list_activity']", text: "List activity"
    %w[widgets.lists.total widgets.lists.items_total widgets.lists.over_time widgets.lists.items_over_time].each do |key|
      assert_includes response.body, key
    end

    get "/admin/sections/lists/widgets/widgets.lists.total"
    assert_response :success
    assert_metric recording_count(LIST_TYPE)

    get "/admin/sections/lists/widgets/widgets.lists.items_total"
    assert_response :success
    assert_metric recording_count(ITEM_TYPE)

    get "/admin/sections/lists/widgets/widgets.lists.over_time"
    assert_response :success
    assert_includes response.body, "Lists over time"
  end

  test "list activity renders the selected range for a site admin" do
    sign_in_as_site_admin
    from, to = preset_bounds
    period = RecordingStudioAdmin::Period.from_preset_key(:last_4_weeks, reference_date: Date.current)
    day = Date.current

    get "/admin/screens/list_activity"

    assert_response :success
    assert_includes response.body, "List activity"
    assert_includes response.body, "Lists created and items added."
    assert_select "turbo-frame#screen-chart[src*='/admin/screens/list_activity/chart']", count: 1
    assert_select "input[name='start_date'][value='#{period.start_date.iso8601}']"
    assert_select "input[name='end_date'][value='#{period.end_date.iso8601}']"
    assert_select "input[name='date_range_preset'][value='last_4_weeks']"
    assert_select "option[value='day']"
    assert_select "option[value='week']"
    assert_select "option[value='month']"
    assert_select "option[value='hour']", count: 0

    get "/admin/screens/list_activity/widgets/widgets.lists.created_in_range"
    assert_response :success
    assert_metric recording_count(LIST_TYPE, from: from, to: to)
    refute_includes response.body, "0%"

    get "/admin/screens/list_activity/widgets/widgets.lists.items_added_in_range"
    assert_response :success
    assert_metric recording_count(ITEM_TYPE, from: from, to: to)

    get "/admin/screens/list_activity/chart"
    assert_response :success
    assert_includes response.body, "Lists created"
    assert_includes response.body, "Items added"
    assert_includes response.body, date_label(day, :day)

    get "/admin/screens/list_activity/chart", params: { group_by: "week" }
    assert_response :success
    assert_includes response.body, "Lists created"
    assert_includes response.body, "Items added"

    get "/admin/screens/list_activity/chart", params: { group_by: "month" }
    assert_response :success
    assert_includes response.body, "Lists created"
    assert_includes response.body, "Items added"

    picked = Date.current - 3
    get "/admin/screens/list_activity/widgets/widgets.lists.created_in_range", params: {
      start_date: picked.iso8601,
      end_date: picked.iso8601
    }
    assert_response :success
    assert_metric recording_count(LIST_TYPE, from: picked.in_time_zone, to: (picked + 1).in_time_zone)
  end

  test "activity series follow the filter window and label dates" do
    bare = RecordingStudioAdmin::Context.new(current_actor: @admin)
    from, to = preset_bounds
    series = RecordingStudioLists::Admin.activity_series(bare)

    assert_equal ["Lists created", "Items added"], series.map { |line| line[:name] }
    assert_equal recording_count(LIST_TYPE, from: from, to: to), sum_series(series.first)
    assert_equal recording_count(ITEM_TYPE, from: from, to: to), sum_series(series.last)
    assert_includes series.first[:data].map { |point| point[:x] }, date_label(Date.current, :day)
    series.each do |line|
      line[:data].each { |point| refute_match(/\A\d{4}-\d{2}-\d{2}\z/, point[:x].to_s) }
    end

    week = RecordingStudioAdmin::Context.new(current_actor: @admin, filter_values: { group_by: :week })
    week_series = RecordingStudioLists::Admin.activity_series(week)
    assert_equal recording_count(LIST_TYPE, from: from, to: to), sum_series(week_series.first)
    week_series.each do |line|
      line[:data].each { |point| refute_match(/\A\d{4}-\d{2}-\d{2}\z/, point[:x].to_s) }
    end

    unknown = RecordingStudioAdmin::Context.new(current_actor: @admin, filter_values: { group_by: :year })
    unknown_series = RecordingStudioLists::Admin.activity_series(unknown)
    assert_includes unknown_series.first[:data].map { |point| point[:x] }, date_label(Date.current, :day)

    day = Date.current - 9
    range = RecordingStudioAdmin::Filters::DateRangeFilter::RangeValue.new(day, day, nil)
    picked = RecordingStudioAdmin::Context.new(
      current_actor: @admin,
      filter_values: { date_range: range, group_by: :month }
    )
    picked_series = RecordingStudioLists::Admin.activity_series(picked)
    assert_equal recording_count(LIST_TYPE, from: day.in_time_zone, to: (day + 1).in_time_zone),
                 sum_series(picked_series.first)
    assert_equal [date_label(day, :month)], picked_series.first[:data].map { |point| point[:x] }

    recent = RecordingStudioLists::Admin.recent_series(bare, "lists.over_time")
    assert_equal recording_count(LIST_TYPE, from: from, to: to), sum_series(recent.first)
    assert_equal :site, RecordingStudioLists::Admin::Section.blast_radius
    assert_equal :site, RecordingStudioLists::Admin::ListActivityScreen.blast_radius
    assert RecordingStudioAdmin.widget_for("widgets.lists.total")
    assert RecordingStudioAdmin.widget_for("widgets.lists.items_added_in_range")
  end

  private

  def sign_in_as_site_admin
    sign_in @admin
    return if RecordingStudioAccessible.authorized?(actor: @admin, recording: @admin_root, role: :view)

    result = RecordingStudioAccessible.grant_access(
      recording: @admin_root,
      actor: @admin,
      role: :admin,
      manager_actor: @seeder
    )
    raise result.error if result.failure?
  end

  def record_page(title)
    RecordingStudio.record!(
      action: "created",
      recordable: Page.new(title: "#{title} #{SecureRandom.hex(4)}"),
      root_recording: @admin_root,
      parent_recording: @admin_root,
      actor: @admin
    ).recording
  end

  def recording_count(type, from: nil, to: nil)
    relation = RecordingStudio::Recording.where(recordable_type: type)
    relation = relation.where(created_at: from...to) if from && to
    relation.count
  end

  def preset_bounds
    period = RecordingStudioAdmin::Period.from_preset_key(:last_4_weeks, reference_date: Date.current)
    [period.start_date.in_time_zone, (period.end_date + 1.day).in_time_zone]
  end

  def date_label(day, bucket)
    RecordingStudioAdmin::DateAxisLabels.call([day], bucket: bucket).first
  end

  def assert_metric(expected)
    assert_select "span", text: expected.to_s
  end

  def sum_series(series)
    Array(series[:data]).sum { |point| point[:y].to_i }
  end
end
