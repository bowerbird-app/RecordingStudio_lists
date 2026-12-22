# frozen_string_literal: true

module RecordingStudioLists
  class RequestCache < ActiveSupport::CurrentAttributes
    attribute :accessible_lists_cache, :membership_cache

    def self.accessible_lists(key)
      cache = (self.accessible_lists_cache ||= {})
      return cache[key] if cache.key?(key)

      cache[key] = yield
    end

    def self.membership_ids(key)
      cache = (self.membership_cache ||= {})
      return cache[key] if cache.key?(key)

      cache[key] = yield
    end

    def self.store_membership(key, ids)
      cache = (self.membership_cache ||= {})
      cache[key] = ids
    end

    def self.membership_cached?(key)
      cache = membership_cache
      cache.is_a?(Hash) && cache.key?(key)
    end

    def self.clear!
      self.accessible_lists_cache = {}
      self.membership_cache = {}
    end
  end
end
