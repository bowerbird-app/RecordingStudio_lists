# frozen_string_literal: true

require_relative "errors"

module RecordingStudioLists
  module Api
    module ListResource
      module_function

      def serialize(recording, context)
        ::RecordingStudioApi::Serializers::ResourceRecordingSerializer.call(
          recording,
          version: context.api_version,
          api: context.api_key
        )
      end

      def payload(context)
        ::RecordingStudioApi::RequestPayload.call(context)
      end

      def parent_recording(context, default_id: nil)
        parent_id = context.parent_id.presence || payload(context)[:parent_id] || payload(context)["parent_id"]
        parent_id = default_id.presence if parent_id.blank?
        if parent_id.blank?
          raise ::RecordingStudioApi::InvalidActionInputError, "parent_id is required for #{Api::TYPE}"
        end

        parent = context.scoped_recordings.find_by(id: parent_id)
        raise ::RecordingStudioApi::NotFoundError, "Parent resource was not found in this API scope" if parent.nil?

        parent
      end

      def connected_parent_recording(context)
        parent_recording(context, default_id: context.root_recording&.id)
      end

      def recording(context)
        recording = context.scoped_recordings.find_by(id: context.id, recordable_type: Api::TYPE)
        raise ::RecordingStudioApi::NotFoundError, "Resource was not found in this API scope" if recording.nil?

        RecordingStudio::Lists.find(recording.id)
      end

      def fields(context)
        payload(context).with_indifferent_access.slice(*Api::WRITABLE_ATTRIBUTES)
      end

      class Index
        def self.call(context)
          Errors.wrap { new(context).payload }
        end

        def initialize(context)
          @context = context
        end

        def payload
          parent = ListResource.connected_parent_recording(@context)
          @context.access_grant.authorize!(recording: parent, role: :view)
          recording = membership_recording(parent)
          pagination = ::RecordingStudioApi::Services::PaginateResourceCollection.call(**pagination_args(parent))
          raise ::RecordingStudioApi::InvalidPaginationTokenError, pagination.error if pagination.failure?

          body = pagination.value.response_body { |recordings, meta|
            collection(recordings, meta, recording, parent)
          }
          { json: body }
        end

        def pagination_args(parent)
          {
            relation: RecordingStudio::Recording.unscoped.where(
              id: AccessibleLists.for(actor: @context.actor, parent:, minimum_role: :view).map(&:id)
            ),
            resource: @context.resource_name,
            recordable_type: @context.recordable_type,
            api: @context.api_key,
            scope_key: "client:#{@context.api_client.id}"
          }.merge(page_params)
        end

        def page_params
          params = @context.params
          {
            limit: params[:limit],
            pagination_token: params[:pagination_token],
            sort: params[:sort],
            order: params[:order],
            count: params[:count]
          }
        end

        def collection(recordings, meta, recording = nil, parent = nil)
          records = recordings.map { |row| ListResource.serialize(row, @context) }
          records = membership_records(records, recording, parent) if recording

          {
            resource: @context.resource_name,
            type: @context.recordable_type.demodulize,
            records: records,
            meta: meta
          }
        end

        def membership_recording(parent)
          id = membership_recording_id
          return if id.blank?

          recording = @context.scoped_recordings.find_by(id: id)
          return accepted_membership_recording(parent, recording) if recording

          outside = RecordingStudio::Recording.find_by(id: id)
          raise missing_recording if outside.nil?

          reject_membership_target!(parent, outside)
          raise missing_recording
        end

        def accepted_membership_recording(parent, recording)
          reject_membership_target!(parent, recording)
          recording
        end

        def missing_recording
          ::RecordingStudioApi::NotFoundError.new("Resource was not found in this API scope")
        end

        def membership_recording_id
          params = @context.params
          params[:recording_id].presence || params["recording_id"].presence
        end

        def reject_membership_target!(parent, recording)
          error = membership_target_error(parent, recording)
          raise error if error
        end

        def membership_target_error(parent, recording)
          AccessibleLists.for(actor: @context.actor, parent:, minimum_role: :view).each do |list|
            error = RecordingStudio::Lists::Services::Add.rejection_error(list, recording)
            return error if error
          end
          RecordingStudio::Lists::Services::Add.rejection_error(membership_anchor(parent), recording)
        end

        # A root leaves root_recording_id blank. Lists under it store that root's id.
        def membership_anchor(parent)
          MembershipAnchor.new(parent.id, RecordingStudio.root_recording_id_for(parent))
        end

        def membership_records(records, recording, parent)
          list_ids = records.map { |record| record[:id] || record["id"] }
          member_ids = RecordingStudio::Lists.member_list_ids(lists: list_ids, recording: recording)
          editable_ids = AccessibleLists.for(
            actor: @context.actor, parent:, minimum_role: :edit
          ).map { |list| list.id.to_s }
          records.map { |record| with_membership(record, member_ids, editable_ids) }
        end

        def with_membership(record, member_ids, editable_ids)
          id = (record[:id] || record["id"]).to_s
          record.merge(
            field_key(record, :contains) => member_ids.include?(id),
            field_key(record, :editable) => editable_ids.include?(id)
          )
        end

        def field_key(record, name)
          record.keys.any? { |key| key.is_a?(Symbol) } ? name : name.to_s
        end
      end

      MembershipAnchor = Struct.new(:id, :root_recording_id)

      class Show
        def self.call(context)
          Errors.wrap do
            list = ListResource.recording(context)
            context.access_grant.authorize!(recording: list, role: :view)
            { json: ListResource.serialize(list, context) }
          end
        end
      end

      class Create
        def self.call(context)
          Errors.wrap { new(context).create }
        end

        def initialize(context)
          @context = context
        end

        def create
          parent = ListResource.connected_parent_recording(@context)
          @context.access_grant.authorize!(recording: parent, role: :edit)
          list = RecordingStudio::Lists.create(**create_args(parent))
          { json: ListResource.serialize(list, @context), status: :created }
        end

        def create_args(parent)
          fields = ListResource.fields(@context)
          {
            parent:, name: fields[:name], description: fields[:description],
            actor: @context.actor, idempotency_key: @context.idempotency_key
          }
        end
      end

      class Update
        def self.call(context)
          Errors.wrap { new(context).update }
        end

        def initialize(context)
          @context = context
        end

        def update
          list = ListResource.recording(@context)
          @context.access_grant.authorize!(recording: list, role: :edit)
          fields = ListResource.fields(@context)
          updated = RecordingStudio::Lists.update(
            list, name: fields[:name], description: fields[:description], actor: @context.actor
          )
          { json: ListResource.serialize(updated, @context) }
        end
      end

      class Destroy
        def self.call(context)
          Errors.wrap do
            list = ListResource.recording(context)
            context.access_grant.authorize!(recording: list, role: :edit)
            serialized = ListResource.serialize(list, context)
            RecordingStudio::Lists.delete(list)
            { json: serialized.merge(deleted: true, deleted_via: "destroyed") }
          end
        end
      end
    end
  end
end
