# frozen_string_literal: true

require_relative "errors"

module RecordingStudioLists
  module Api
    module MembershipActions
      module_function

      def register!(api)
        register_add(api)
        register_remove(api)
        register_items(api)
        register_addable(api) if RecordingStudioLists::Api.operations_api?(api)
      end

      def register_add(api)
        register_action(name: :list_add, api:, handler: Add, required_role: :edit,
                        input_contract: add_contract, docs: add_docs)
      end

      def register_remove(api)
        register_action(name: :list_remove, api:, handler: Remove, required_role: :edit,
                        input_contract: remove_contract, docs: remove_docs)
      end

      def register_items(api)
        register_action(name: :list_items, api:, handler: Items, required_role: :view,
                        input_contract: empty_contract, docs: items_docs)
      end

      def register_addable(api)
        register_action(name: :list_addable, api:, handler: Addable, required_role: :view,
                        input_contract: empty_contract, docs: addable_docs)
      end

      def register_action(name:, **)
        return if already_registered?(name, **)

        ::RecordingStudioApi.register_capability_action(name, **action_options(**))
      end

      def already_registered?(name, api:, handler:, **)
        existing = ::RecordingStudioApi.capability_action(name, api:)
        return false unless existing
        return true if existing.handler == handler

        raise ::RecordingStudioApi::ConfigurationError, "API capability action #{name} is already registered"
      end

      def action_options(api:, handler:, required_role:, input_contract:, docs:)
        {
          capability: :list_membership, version: "1.0.0", http_verb: http_verb_for(handler), required_role:,
          handler:, input_contract:, serializer: serializer_for(handler),
          openapi: docs, api:
        }
      end

      def add_docs
        ToolDescriptions.add
      end

      def remove_docs
        ToolDescriptions.remove
      end

      def items_docs
        ToolDescriptions.items
      end

      def addable_docs
        ToolDescriptions.addable
      end

      def add_contract
        recording_id_contract(ToolCopy::ADD_RECORDING_ID)
      end

      def remove_contract
        recording_id_contract(ToolCopy::REMOVE_RECORDING_ID)
      end

      def http_verb_for(handler)
        [Items, Addable].include?(handler) ? :get : :post
      end

      def serializer_for(handler)
        return method(:serialize_recordings) if [Items, Addable].include?(handler)
        return method(:serialize_added_list) if handler == Add
        return method(:serialize_removed_list) if handler == Remove

        nil
      end

      def serialize_recordings(recordings, **)
        { records: Array(recordings).map { |recording| { id: recording.id, type: recording.recordable_type } } }
      end

      def serialize_added_list(recording, **)
        serialize_list(recording, contains: true)
      end

      def serialize_removed_list(recording, **)
        serialize_list(recording, contains: false)
      end

      def serialize_list(recording, contains:)
        record = ::RecordingStudioApi::Serializers::ResourceRecordingSerializer.call(recording)
        record.merge(contains_key(record) => contains)
      end

      def contains_key(record)
        record.keys.any? { |key| key.is_a?(Symbol) } ? :contains : "contains"
      end

      def recording_id_contract(description)
        {
          reject_unknown: false,
          fields: {
            recording_id: { type: :string, required: true, allow_blank: false, description: description }
          }
        }
      end

      def empty_contract
        { reject_unknown: false, fields: {} }
      end

      class Add
        def self.call(context)
          Errors.wrap do
            context.access_grant.authorize!(recording: context.recording, role: :edit)
            RecordingStudio::Lists.add(context.recording, context.params[:recording_id], actor: context.actor)
            context.recording
          end
        end
      end

      class Remove
        def self.call(context)
          Errors.wrap do
            context.access_grant.authorize!(recording: context.recording, role: :edit)
            RecordingStudio::Lists.remove(context.recording, context.params[:recording_id])
            context.recording
          end
        end
      end

      class Items
        def self.call(context)
          Errors.wrap do
            context.access_grant.authorize!(recording: context.recording, role: :view)
            RecordingStudio::Lists.items(context.recording, actor: context.actor)
          end
        end
      end

      class Addable
        def self.call(context)
          Errors.wrap do
            context.access_grant.authorize!(recording: context.recording, role: :view)
            RecordingStudio::Lists.addable(context.recording)
          end
        end
      end
    end
  end
end
