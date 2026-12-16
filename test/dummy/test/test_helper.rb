# frozen_string_literal: true

ENV["RAILS_ENV"] ||= "test"

require_relative "../../simplecov_helper"
require_relative "../config/environment"
require "rails/test_help"
require "recording_studio_api/test_helpers"

module ActiveSupport
  class TestCase
    include RecordingStudioApi::TestHelpers
  end
end
