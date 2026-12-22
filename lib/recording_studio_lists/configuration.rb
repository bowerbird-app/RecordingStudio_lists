# frozen_string_literal: true

module RecordingStudioLists
  class Configuration
    attr_accessor :api_key, :enable_feature_x, :timeout
    attr_reader :hooks, :layout, :target_readable

    def initialize
      @api_key = ENV.fetch("RECORDING_STUDIO_LISTS_API_KEY", nil)
      @enable_feature_x = false
      @timeout = 5
      @hooks = RecordingStudio::Hooks.new
      @layout = nil
      @target_readable = TargetReadable.default
    end

    def layout=(value)
      @layout = RecordingStudio::Layout.accept(value)
    end

    def target_readable=(value)
      raise ArgumentError, "target_readable must be a callable" unless value.respond_to?(:call)

      @target_readable = value
    end

    def to_h
      {
        api_key: api_key,
        enable_feature_x: enable_feature_x,
        timeout: timeout,
        hooks_registered: hooks.instance_variable_get(:@registry).transform_values(&:size)
      }
    end

    def merge!(hash)
      return unless hash.respond_to?(:each)

      hash.each do |k, v|
        key = k.to_s
        setter = "#{key}="
        public_send(setter, v) if respond_to?(setter)
      end
    end
  end
end
