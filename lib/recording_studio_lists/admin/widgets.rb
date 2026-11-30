# frozen_string_literal: true

module RecordingStudioLists
  module Admin
    module Widgets
      TOTAL = RecordingStudioAdmin::Widget.new("widgets.lists.total", blast_radius: :site) do
        type :number
        title "Lists"
        info "How many lists exist right now."
        value { |context| RecordingStudioLists::Admin.summary_value("lists.total").call(context) }
        hide_change
        hide_period
        link_to { |context| context.admin_screen_path("list_activity") }
      end

      ITEMS_TOTAL = RecordingStudioAdmin::Widget.new("widgets.lists.items_total", blast_radius: :site) do
        type :number
        title "List items"
        info "How many items are on lists right now."
        value { |context| RecordingStudioLists::Admin.summary_value("list_items.total").call(context) }
        hide_change
        hide_period
        link_to { |context| context.admin_screen_path("list_activity") }
      end

      OVER_TIME = RecordingStudioAdmin::Widget.new("widgets.lists.over_time", blast_radius: :site) do
        type :chart
        title "Lists over time"
        info "Lists created each day, for the last 4 weeks."
        chart_type :line
        hide_change
        series { |context| RecordingStudioLists::Admin.recent_series(context, "lists.over_time") }
        chart_options { { xaxis: { labels: { show: false } }, tooltip: { enabled: true } } }
        link_to { |context| context.admin_screen_path("list_activity") }
      end

      ITEMS_OVER_TIME = RecordingStudioAdmin::Widget.new("widgets.lists.items_over_time", blast_radius: :site) do
        type :chart
        title "List items over time"
        info "Items added each day, for the last 4 weeks."
        chart_type :line
        hide_change
        series { |context| RecordingStudioLists::Admin.recent_series(context, "list_items.over_time") }
        chart_options { { xaxis: { labels: { show: false } }, tooltip: { enabled: true } } }
        link_to { |context| context.admin_screen_path("list_activity") }
      end

      CREATED_IN_RANGE = RecordingStudioAdmin::Widget.new(
        "widgets.lists.created_in_range",
        blast_radius: :site
      ) do
        type :number
        title "Lists created"
        info "Lists created in the selected range."
        hide_change
        value { |context| RecordingStudioLists::Admin.period_total(context, "lists.over_time") }
        metadata { |context| { period_label: context.period_label } }
      end

      ITEMS_ADDED_IN_RANGE = RecordingStudioAdmin::Widget.new(
        "widgets.lists.items_added_in_range",
        blast_radius: :site
      ) do
        type :number
        title "Items added"
        info "Items added in the selected range."
        hide_change
        value { |context| RecordingStudioLists::Admin.period_total(context, "list_items.over_time") }
        metadata { |context| { period_label: context.period_label } }
      end

      def self.register!
        [
          TOTAL,
          ITEMS_TOTAL,
          OVER_TIME,
          ITEMS_OVER_TIME,
          CREATED_IN_RANGE,
          ITEMS_ADDED_IN_RANGE
        ].each { |widget| RecordingStudioAdmin.register_widget(widget) }
      end
    end
  end
end
