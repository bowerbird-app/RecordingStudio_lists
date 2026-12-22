# frozen_string_literal: true

require "uri"

module RecordingStudio
  module Lists
    module SafeUrl
      module_function

      def sanitize(target)
        return if target.blank?

        candidate = target.to_s.strip
        return InternalPath.sanitize(candidate) if candidate.start_with?("/")

        absolute_http(candidate)
      rescue URI::InvalidURIError
        nil
      end

      def absolute_http(candidate)
        return if candidate.match?(/[[:cntrl:]]/)

        parsed = URI.parse(candidate)
        return unless parsed.is_a?(URI::HTTP)
        return if parsed.host.blank?
        return if parsed.userinfo.present?

        candidate
      end
      private_class_method :absolute_http
    end
  end
end
