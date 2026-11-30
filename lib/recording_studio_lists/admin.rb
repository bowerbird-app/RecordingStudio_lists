# frozen_string_literal: true

module RecordingStudioLists
  module Admin
    BUCKETS = %i[day week month].freeze
    SITE = { site_authorized: true, scope: :site, cache: false }.freeze

    class << self
      def register!
        return unless defined?(::RecordingStudioAdmin)
        return unless defined?(::RecordingStudioMetrics)

        RecordingStudioAdmin.register_section(Section)
        RecordingStudioAdmin.register_screen(ListActivityScreen)
        Widgets.register!
      end

      def summary_value(identifier)
        RecordingStudioMetrics::Admin.summary_value(identifier, **SITE)
      end

      def recent_series(context, identifier)
        start_at, end_at = preset_window
        metric_series(identifier, context, interval: :day, start_at: start_at, end_at: end_at)
      end

      def activity_series(context)
        start_at, end_at = window_for(context)
        interval = bucket_for(context)
        window = [start_at, end_at]
        [
          labeled_series("lists.over_time", "Lists created", context, interval, window),
          labeled_series("list_items.over_time", "Items added", context, interval, window)
        ]
      end

      def period_total(context, identifier)
        start_at, end_at = window_for(context)
        series = metric_series(identifier, context, interval: bucket_for(context), start_at: start_at, end_at: end_at)
        Array(series.first[:data]).sum { |point| point[:y].to_i }
      end

      private

      def bucket_for(context)
        value = context.filter_value(:group_by) if context.respond_to?(:filter_value)
        bucket = value.to_sym if value.respond_to?(:to_sym)
        BUCKETS.include?(bucket) ? bucket : :day
      end

      def window_for(context)
        range = context.filter_value(:date_range) if context.respond_to?(:filter_value)
        return preset_window unless range.respond_to?(:start_date) && range.start_date && range.end_date

        [range.start_date.in_time_zone, (range.end_date + 1.day).in_time_zone]
      end

      def preset_window
        period = RecordingStudioAdmin::Period.from_preset_key(:last_4_weeks, reference_date: Date.current)
        [period.start_date.in_time_zone, (period.end_date + 1.day).in_time_zone]
      end

      def metric_series(identifier, context, interval:, start_at:, end_at:)
        RecordingStudioMetrics::Admin.chart_series(
          identifier,
          admin_context: context,
          interval: interval,
          start_at: start_at,
          end_at: end_at,
          **SITE
        )
      end

      def labeled_series(identifier, name, context, interval, window)
        start_at, end_at = window
        series = metric_series(identifier, context, interval: interval, start_at: start_at, end_at: end_at).first
        points = Array(series[:data]).map { |point| { x: point[:x], y: point[:y] } }
        labels = date_labels(points, interval)
        { name: name, data: points.each_with_index.map { |point, index| { x: labels[index], y: point[:y] } } }
      end

      def date_labels(points, interval)
        RecordingStudioAdmin::DateAxisLabels.call(points.map { |point| point[:x] }, bucket: interval)
      end
    end
  end
end

require_relative "admin/section"
require_relative "admin/widgets"
require_relative "admin/list_activity_screen"
