# frozen_string_literal: true

module RecordingStudioLists
  module Admin
    class ListActivityScreen < RecordingStudioAdmin::Screen
      key "list_activity"
      icon :chart_bar
      title "List activity"
      subtitle "Lists created and items added."
      blast_radius :site

      query { |_context| RecordingStudio::Recording.none }

      filter :date_range, field: :created_at, default: :last_4_weeks
      filter :group_by, values: %i[day week month], default: :day

      summary do
        hide_metric
        hide_change
        hide_period
      end

      widget "widgets.lists.created_in_range"
      widget "widgets.lists.items_added_in_range"

      chart do
        title "Over time"
        type :line
        series { |context| RecordingStudioLists::Admin.activity_series(context) }
      end
    end
  end
end
