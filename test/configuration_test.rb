# frozen_string_literal: true

require "test_helper"

class ConfigurationTest < Minitest::Test
  def setup
    @configuration = RecordingStudioLists::Configuration.new
  end

  def test_merge_updates_known_attributes
    @configuration.merge!(api_key: "abc123", timeout: 9, enable_feature_x: true)

    assert_equal "abc123", @configuration.api_key
    assert_equal 9, @configuration.timeout
    assert_equal true, @configuration.enable_feature_x
  end

  def test_merge_ignores_unknown_keys
    @configuration.merge!(unknown_key: "ignored", timeout: 7)

    refute_respond_to @configuration, :unknown_key
    assert_equal 7, @configuration.timeout
  end

  def test_merge_with_non_enumerable_is_noop
    original = @configuration.to_h

    @configuration.merge!(nil)

    assert_nil @configuration.api_key if original[:api_key].nil?
    assert_equal original[:api_key], @configuration.api_key unless original[:api_key].nil?
    assert_equal original[:timeout], @configuration.timeout
    assert_equal original[:enable_feature_x], @configuration.enable_feature_x
  end

  def test_initialize_uses_environment_api_key_and_defaults
    previous_value = ENV.fetch("RECORDING_STUDIO_LISTS_API_KEY", nil)
    ENV["RECORDING_STUDIO_LISTS_API_KEY"] = "env-token"

    configuration = RecordingStudioLists::Configuration.new

    assert_equal "env-token", configuration.api_key
    assert_equal false, configuration.enable_feature_x
    assert_equal 5, configuration.timeout
    assert_instance_of RecordingStudio::Hooks, configuration.hooks
  ensure
    ENV["RECORDING_STUDIO_LISTS_API_KEY"] = previous_value
  end

  def test_merge_accepts_string_keys
    @configuration.merge!("api_key" => "string-key", "timeout" => 12)

    assert_equal "string-key", @configuration.api_key
    assert_equal 12, @configuration.timeout
  end

  def test_to_h_reports_registered_hook_counts
    @configuration.hooks.before_initialize { nil }
    @configuration.hooks.before_initialize { nil }
    @configuration.hooks.after_service { nil }

    result = @configuration.to_h

    assert_equal 2, result.fetch(:hooks_registered).fetch(:before_initialize)
    assert_equal 1, result.fetch(:hooks_registered).fetch(:after_service)
  end

  def test_configure_without_block_is_safe
    RecordingStudioLists.configure

    assert_kind_of RecordingStudioLists::Configuration, RecordingStudioLists.configuration
  end

  def test_layout_defaults_to_nil_and_rejects_invalid_values
    assert_nil @configuration.layout

    @configuration.layout = false
    assert_equal false, @configuration.layout

    @configuration.layout = "admin"
    assert_equal "admin", @configuration.layout

    callable = ->(controller:) { controller }
    @configuration.layout = callable
    assert_equal callable, @configuration.layout

    assert_raises(ArgumentError) { @configuration.layout = "  " }
    assert_equal callable, @configuration.layout
    assert_raises(ArgumentError) { @configuration.layout = ->(_controller) { "admin" } }
    assert_equal callable, @configuration.layout
  end

  def test_target_readable_defaults_to_accessible_view_and_rejects_a_non_callable
    callable = @configuration.target_readable

    assert_respond_to callable, :call
    assert_equal false, callable.call(recording: nil, actor: Object.new)
    assert_equal false, callable.call(recording: Object.new, actor: nil)

    replacement = ->(recording:, actor:, **) { recording.present? && actor.present? }
    @configuration.target_readable = replacement
    assert_equal replacement, @configuration.target_readable
    assert_raises(ArgumentError) { @configuration.target_readable = "view" }
    assert_equal replacement, @configuration.target_readable
  end

  def test_lists_controllers_do_not_hardcode_a_recording_studio_layout
    assert_empty RecordingStudio::Layout.hardcoded_layout_paths(RecordingStudioLists::Engine.root)
  end
end
