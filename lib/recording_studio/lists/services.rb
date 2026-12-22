# frozen_string_literal: true

require "digest"

module RecordingStudio
  module Lists
    module Services
      LIST_TYPE = "RecordingStudio::Lists::List"
      ITEM_TYPE = "RecordingStudio::Lists::ListItem"

      module Resolve
        RESULT = RecordingStudio::Services::BaseService::Result

        def recording_for(recording_or_id)
          return recording_or_id if recording_or_id.is_a?(RecordingStudio::Recording)
          return if recording_or_id.blank?

          RecordingStudio::Recording.find_by(id: recording_or_id)
        end

        def require_list(recording_or_id)
          recording = recording_for(recording_or_id)
          return recording if recording&.recordable_type == LIST_TYPE

          halt(InvalidList.new)
        end

        def require_target(recording_or_id)
          recording = recording_for(recording_or_id)
          return recording if recording&.persisted?

          halt(MissingTarget.new)
        end

        def halt(error)
          RESULT.new(success: false, error: error)
        end

        def list_item_recordings(list)
          ordered_list_item_recordings(list).includes(recordable: :item_recording).to_a
        end

        def ordered_list_item_recordings(list)
          return list.recording_studio_orderable_children if list.respond_to?(:recording_studio_orderable_children)

          RecordingStudio::Recording
            .where(parent_recording_id: list.id, recordable_type: ITEM_TYPE)
            .reorder(:recording_studio_orderable_position, :created_at, :id)
        end

        def lock_list!(list)
          # lock is lazy until the relation loads.
          RecordingStudio::Recording.lock_ids!([list.id]).load
        end
      end

      class Create < RecordingStudio::Services::BaseService
        include Resolve

        def initialize(parent:, name:, description: nil, idempotency_key: nil, actor: nil)
          super()
          @parent = parent
          @name = name
          @description = description
          @idempotency_key = idempotency_key
          @actor = actor
        end

        def perform
          return halt(BlankName.new) if @name.to_s.strip.empty?

          parent = allowed_parent
          return parent if parent.is_a?(RESULT)

          success(create_recording(parent))
        end

        private

        def allowed_parent
          parent = recording_for(@parent)
          allowed = parent&.persisted? && RecordingStudio.parent_allowed?(child_type: LIST_TYPE,
                                                                          parent_recording: parent)
          return halt(ParentNotAllowed.new) unless allowed

          parent
        end

        def create_recording(parent)
          key = @idempotency_key.presence
          return record_list(parent, nil) unless key

          # record! reuses an idempotency key only after a recording already exists.
          with_idempotency_lock(key) { existing_list(key) || record_list(parent, key) }
        end

        def record_list(parent, key)
          list = RecordingStudio::Lists::List.new(name: @name.to_s.strip, description: @description.presence)
          RecordingStudio.record!(
            action: "created",
            recordable: list,
            root_recording: parent.root_recording_or_self,
            parent_recording: parent,
            actor: @actor,
            idempotency_key: key
          ).recording
        end

        def existing_list(key)
          RecordingStudio::Event
            .joins(:recording)
            .where(action: "created", idempotency_key: key)
            .where(recording_studio_recordings: { recordable_type: LIST_TYPE })
            .order(:created_at, :id)
            .first
            &.recording
        end

        def with_idempotency_lock(key)
          lock_id = Digest::SHA256.digest(key.to_s).unpack1("q>")
          RecordingStudio::Recording.transaction do
            RecordingStudio::Recording.connection.execute("SELECT pg_advisory_xact_lock(#{lock_id.to_i})")
            yield
          end
        end
      end

      class Add < RecordingStudio::Services::BaseService
        include Resolve

        def initialize(list:, target:, actor: nil)
          super()
          @list = list
          @target = target
          @actor = actor
        end

        def perform
          list = require_list(@list)
          return list if list.is_a?(RESULT)

          target = require_target(@target)
          return target if target.is_a?(RESULT)

          actor = RecordingStudioLists::TargetReadable.resolved_actor(@actor)
          error = self.class.rejection_error(list, target, actor: actor)
          return halt(error) if error

          append_membership(list, target, actor: actor)
          success(target)
        end

        def self.rejection_error(list, target, actor: nil)
          return SelfTarget.new if target.id == list.id
          return ListItemTarget.new if target.recordable_type == ITEM_TYPE

          readability_error(list, target, actor)
        end

        def self.readability_error(list, target, actor)
          actor = RecordingStudioLists::TargetReadable.resolved_actor(actor)
          return different_root_without_actor(list, target) if actor.blank?
          return if RecordingStudioLists::TargetReadable.allowed?(recording: target, actor: actor)

          UnreadableTarget.new
        end

        def self.different_root_without_actor(list, target)
          DifferentRoot.new if target.root_recording_id != list.root_recording_id
        end

        private

        def append_membership(list, target, actor: nil)
          RecordingStudio::Recording.transaction do
            lock_list!(list)
            next if member?(list, target)

            child = list.record(RecordingStudio::Lists::ListItem, parent_recording: list, actor: actor) do |item|
              item.item_recording = target
            end
            place_at_end!(list, child)
          end
        end

        def member?(list, target)
          list_item_recordings(list).any? do |child|
            child.recordable.item_recording_id.to_s == target.id.to_s
          end
        end

        def place_at_end!(list, child)
          # Write max+1 only. Do not call Orderable append!/reorder! — those
          # renumber siblings and may log a "reordered" event / run Orderable's
          # access check. Membership add matches main: no reorder side effects.
          assign_next_orderable_position!(list, child)
        end

        def assign_next_orderable_position!(list, child)
          child.update!(recording_studio_orderable_position: next_orderable_position(list, excluding: child))
        end

        def next_orderable_position(list, excluding:)
          siblings = list_item_recordings(list).reject { |recording| recording.id == excluding.id }
          positions = siblings.filter_map(&:recording_studio_orderable_position)
          return 1 if positions.empty?

          positions.max + 1
        end
      end

      class Remove < RecordingStudio::Services::BaseService
        include Resolve

        def initialize(list:, target:)
          super()
          @list = list
          @target = target
        end

        def perform
          list = require_list(@list)
          return list if list.is_a?(RESULT)

          target = require_target(@target)
          return target if target.is_a?(RESULT)

          removed = destroy_membership(list, target)
          return removed if removed.is_a?(RESULT)

          success(target)
        end

        private

        def destroy_membership(list, target)
          child = nil
          RecordingStudio::Recording.transaction do
            lock_list!(list)
            child = list_item_recordings(list).find do |item|
              item.recordable.item_recording_id.to_s == target.id.to_s
            end
            child&.destroy!
          end
          halt(NotOnList.new) unless child
        end
      end

      class Items < RecordingStudio::Services::BaseService
        include Resolve

        def initialize(list:, actor: nil)
          super()
          @list = list
          @actor = actor
        end

        def perform
          list = require_list(@list)
          return list if list.is_a?(RESULT)

          targets = list_item_recordings(list).map { |child| child.recordable.item_recording }
          targets = readable_targets(targets)
          ActiveRecord::Associations::Preloader.new(records: targets.compact, associations: :recordable).call
          success(targets)
        end

        private

        def readable_targets(targets)
          actor = RecordingStudioLists::TargetReadable.resolved_actor(@actor)
          list = recording_for(@list)
          return same_root_targets(targets, list) if actor.blank?

          targets.select do |recording|
            RecordingStudioLists::TargetReadable.allowed?(recording: recording, actor: actor)
          end
        end

        def same_root_targets(targets, list)
          targets.select { |recording| recording&.root_recording_id == list.root_recording_id }
        end
      end

      class Lists < RecordingStudio::Services::BaseService
        include Resolve

        def initialize(parent:)
          super()
          @parent = parent
        end

        def perform
          parent = recording_for(@parent)
          return halt(ParentNotAllowed.new) unless parent&.persisted?

          recordings = parent.child_recordings.where(recordable_type: LIST_TYPE).includes(:recordable).to_a
          ordered = recordings.sort_by { |recording| [recording.recordable.name.to_s, recording.id.to_s] }
          success(ordered)
        end
      end

      class Find < RecordingStudio::Services::BaseService
        include Resolve

        def initialize(id:)
          super()
          @id = id
        end

        def perform
          list = require_list(@id)
          return list if list.is_a?(RESULT)

          success(list)
        end
      end

      class Update < RecordingStudio::Services::BaseService
        include Resolve

        def initialize(list:, name:, description: nil, actor: nil)
          super()
          @list = list
          @name = name
          @description = description
          @actor = actor
        end

        def perform
          list = require_list(@list)
          return list if list.is_a?(RESULT)
          return halt(BlankName.new) if @name.to_s.strip.empty?

          success(revise_list(list))
        end

        private

        def revise_list(list)
          RecordingStudio::Recording.transaction do
            lock_list!(list)
            list.reload
            list.root_recording_or_self.revise(list, actor: @actor) do |recordable|
              recordable.name = @name.to_s.strip
              recordable.description = @description.presence
            end
          end
        end
      end

      class Addable < RecordingStudio::Services::BaseService
        include Resolve

        def initialize(list:)
          super()
          @list = list
        end

        def perform
          list = require_list(@list)
          return list if list.is_a?(RESULT)

          success(addable_recordings(list))
        end

        private

        def addable_recordings(list)
          scope = RecordingStudio::Recording.where(root_recording_id: list.root_recording_id)
          exclude_listed(scope, list).order(:created_at, :id).to_a
        end

        def exclude_listed(scope, list)
          taken_ids = list_item_recordings(list).map { |child| child.recordable.item_recording_id }
          scope = scope.where.not(id: list.id)
          scope = scope.where.not(recordable_type: [LIST_TYPE, ITEM_TYPE])
          return scope if taken_ids.empty?

          scope.where.not(id: taken_ids)
        end
      end

      class Membership
        JOIN = "INNER JOIN recording_studio_list_items " \
               "ON recording_studio_list_items.id = recording_studio_recordings.recordable_id"

        def self.list_ids(lists:, recording:)
          ids = parent_ids(lists)
          recording_id = recording_id_for(recording)
          return Set.new if ids.empty? || recording_id.blank?

          key = membership_key(ids, recording_id)
          RecordingStudioLists::RequestCache.membership_ids(key) { member_parent_ids(ids, recording_id) }
        end

        def self.list_ids_by_recording(lists:, recordings:)
          ids = parent_ids(lists)
          recording_ids = recording_ids_for(recordings)
          grouped = recording_ids.to_h { |recording_id| [recording_id.to_s, Set.new] }
          return grouped if ids.empty? || recording_ids.empty?

          preload_missing(ids, recording_ids)
          recording_ids.each_with_object(grouped) do |recording_id, result|
            result[recording_id.to_s] = list_ids(lists: ids, recording: recording_id)
          end
        end

        def self.preload_missing(list_ids, recording_ids)
          missing = recording_ids.reject do |recording_id|
            RecordingStudioLists::RequestCache.membership_cached?(membership_key(list_ids, recording_id))
          end
          store_memberships(list_ids, missing) if missing.any?
        end

        def self.preload(lists:, recordings:)
          list_ids_by_recording(lists:, recordings:)
          nil
        end

        def self.parent_ids(lists)
          Array(lists).filter_map { |list| list.respond_to?(:id) ? list.id : list }
        end

        def self.recording_id_for(recording)
          recording.respond_to?(:id) ? recording.id : recording
        end

        def self.recording_ids_for(recordings)
          Array(recordings).filter_map { |recording| recording_id_for(recording) }.uniq
        end

        def self.membership_key(list_ids, recording_id)
          [list_ids.map(&:to_s).sort, recording_id.to_s]
        end

        def self.store_memberships(list_ids, recording_ids)
          grouped = Hash.new { |hash, key| hash[key] = Set.new }
          member_rows(list_ids, recording_ids).each do |list_id, recording_id|
            grouped[recording_id.to_s] << list_id.to_s
          end
          recording_ids.each do |recording_id|
            RecordingStudioLists::RequestCache.store_membership(
              membership_key(list_ids, recording_id),
              grouped[recording_id.to_s]
            )
          end
        end

        def self.member_parent_ids(ids, recording_id)
          member_rows(ids, [recording_id]).map(&:first).to_set(&:to_s)
        end

        def self.member_rows(ids, recording_ids)
          RecordingStudio::Recording
            .kept
            .joins(JOIN)
            .where(parent_recording_id: ids, recordable_type: ITEM_TYPE)
            .where(recording_studio_list_items: { item_recording_id: recording_ids })
            .distinct
            .pluck(:parent_recording_id, "recording_studio_list_items.item_recording_id")
        end
        private_class_method :parent_ids, :recording_id_for, :recording_ids_for, :membership_key,
                             :preload_missing, :store_memberships, :member_parent_ids, :member_rows
      end

      class Delete < RecordingStudio::Services::BaseService
        include Resolve

        def initialize(list:)
          super()
          @list = list
        end

        def perform
          recording = recording_for(@list)
          return success(nil) if recording.nil?
          return halt(InvalidList.new) unless recording.recordable_type == LIST_TYPE

          destroy_list(recording)
          success(recording)
        end

        private

        def destroy_list(recording)
          RecordingStudio::Recording.transaction do
            lock_list!(recording)
            children = RecordingStudio::Recording.where(parent_recording_id: recording.id).to_a
            owned, _others = children.partition { |child| child.recordable_type == ITEM_TYPE }
            owned.each(&:destroy!)
            recording.destroy!
          end
        end
      end
    end
  end
end
