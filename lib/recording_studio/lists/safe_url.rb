# frozen_string_literal: true

require "uri"

module RecordingStudio
  module Lists
    module SafeUrl
      module_function

      def sanitize(target, allowed_host: nil)
        return if target.blank?

        candidate = target.to_s.strip
        return InternalPath.sanitize(candidate) if candidate.start_with?("/")

        absolute_http(candidate, allowed_host: allowed_host)
      rescue URI::InvalidURIError
        nil
      end

      def absolute_http(candidate, allowed_host: nil)
        return if candidate.match?(/[[:cntrl:]]/)

        parsed = URI.parse(candidate)
        return unless parsed.is_a?(URI::HTTP)
        return if parsed.host.blank?
        return if parsed.userinfo.present?
        return if allowed_host.present? && !parsed.host.casecmp?(allowed_host.to_s)

        candidate
      end
      private_class_method :absolute_http
    end
  end
end
