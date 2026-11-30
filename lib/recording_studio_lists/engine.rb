# frozen_string_literal: true

require_relative "api"
require_relative "mcp_copy"
require_relative "metrics"

module RecordingStudioLists
  class Engine < ::Rails::Engine
    isolate_namespace RecordingStudioLists

    class << self
      def apply_model_extensions(target)
        apply_extensions(target, extensions_for(:model, extension_keys_for(target)))
      end

      def apply_controller_extensions(target)
        apply_extensions(target, extensions_for(:controller, extension_keys_for(target)))
      end

      private

      def extensions_for(kind, names)
        hooks = RecordingStudioLists.configuration.hooks
        method = kind == :model ? :model_extensions_for : :controller_extensions_for
        Array(names).flat_map { |name| hooks.public_send(method, name) }
      end

      def apply_extensions(target, extensions)
        return unless target

        applied = target.instance_variable_get(:@recording_studio_lists_applied_extensions) || identity_hash

        extensions.flatten.compact.each do |extension|
          next if applied[extension]

          target.class_eval(&extension)
          applied[extension] = true
        end

        target.instance_variable_set(:@recording_studio_lists_applied_extensions, applied)
      end

      def extension_keys_for(target)
        [target.name, target.name&.demodulize].compact.uniq.map(&:to_sym)
      end

      def identity_hash
        {}.compare_by_identity
      end
    end

    initializer "recording_studio_lists.register_shipped_english",
                before: "recording_studio.load_shipped_english" do
      RecordingStudio::Translation.register_shipped_english(
        root.join("config/locales/en.yml")
      )
    end

    initializer "recording_studio_lists.before_initialize", before: "recording_studio_lists.load_config" do |_app|
      RecordingStudioLists.configuration.hooks.run(:before_initialize, self)
    end

    initializer "recording_studio_lists.load_config" do |app|
      RecordingStudioLists.load_configuration(app)
    end

    initializer "recording_studio_lists.after_initialize", after: "recording_studio_lists.load_config" do |_app|
      RecordingStudioLists.configuration.hooks.run(:after_initialize, self)
    end

    initializer "recording_studio_lists.apply_model_extensions" do
      config.to_prepare do
        next unless defined?(ActiveRecord::Base)

        ActiveRecord::Base.descendants.each do |model|
          next if model.abstract_class?

          RecordingStudioLists::Engine.apply_model_extensions(model)
        end
      end
    end

    initializer "recording_studio_lists.apply_controller_extensions" do
      config.to_prepare do
        next unless defined?(ActionController::Base)

        ActionController::Base.descendants.each do |controller|
          RecordingStudioLists::Engine.apply_controller_extensions(controller)
        end
      end
    end

    initializer "recording_studio_lists.assets" do |app|
      app.config.assets.paths << root.join("app/javascript") if app.config.respond_to?(:assets)
    end

    initializer "recording_studio_lists.importmap", before: "importmap" do |app|
      next unless app.config.respond_to?(:importmap)

      app.config.importmap.paths << root.join("config/importmap.rb")
    end

    initializer "recording_studio_lists.helpers" do
      ActiveSupport.on_load(:action_controller_base) do
        helper RecordingStudioLists::Engine.helpers
      end
    end

    initializer "recording_studio_lists.recordable_types", after: :load_config_initializers do
      next unless defined?(RecordingStudio)

      [
        "RecordingStudio::Lists::List",
        "RecordingStudio::Lists::ListItem"
      ].each do |type_name|
        RecordingStudio.register_recordable_type(type_name)
      end
    end

    initializer "recording_studio_lists.api" do
      config.to_prepare { Api.register! }
    end

    initializer "recording_studio_lists.mcp", after: "recording_studio_lists.api" do
      config.to_prepare { McpCopy.register! }
    end

    initializer "recording_studio_lists.metrics", after: "recording_studio_lists.mcp" do
      config.to_prepare { Metrics.register! }
    end

    initializer "recording_studio_lists.admin", after: "recording_studio_lists.metrics" do
      config.to_prepare do
        next unless defined?(::RecordingStudioAdmin)

        require "recording_studio_lists/admin"
        RecordingStudioLists::Admin.register!
      end
    end
  end
end
