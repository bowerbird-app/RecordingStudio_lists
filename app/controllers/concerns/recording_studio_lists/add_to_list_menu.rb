# frozen_string_literal: true

module RecordingStudioLists
  module AddToListMenu
    extend ActiveSupport::Concern

    def add_to_list_menu
      @menu = add_to_list_menu_assigns
      render :add_to_list_menu, layout: false
    rescue RecordingStudio::Lists::ParentNotAllowed, RecordingStudio::Lists::MissingTarget
      head :not_found
    end

    private

    def add_to_list_menu_assigns
      target = menu_target_recording
      place = menu_parent_recording
      ensure_menu_target_in_place!(target, place)
      sequence = menu_sequence
      return_path = safe_return_path
      menu_payload(target, place, sequence, return_path)
    end

    def menu_payload(target, place, sequence, return_path)
      lists = lists_for(place, minimum_role: :edit)
      {
        rows: helpers.add_to_list_menu_rows(lists, target, sequence),
        new_list_href: helpers.add_to_list_menu_new_href(target, return_path),
        recording_id: target.id,
        return_to: return_path,
        sequence:,
        frame_id: helpers.add_to_list_menu_frame_id(sequence, target.id)
      }
    end

    def menu_target_recording
      target = RecordingStudio::Recording.find_by(id: params[:recording_id])
      raise RecordingStudio::Lists::MissingTarget if target.nil?

      target
    end

    def menu_parent_recording
      parent_id = params[:parent_id].presence
      return parent_recording if parent_id.blank?

      parent = RecordingStudio::Recording.find_by(id: parent_id)
      raise RecordingStudio::Lists::ParentNotAllowed if parent.nil?

      parent
    end

    def ensure_menu_target_in_place!(target, place)
      root_id = place.root_recording_or_self.id
      return if target.id == place.id || target.root_recording_id == root_id

      raise RecordingStudio::Lists::ParentNotAllowed
    end

    def menu_sequence
      sequence = params[:sequence].to_s
      raise RecordingStudio::Lists::MissingTarget unless sequence.match?(/\A[1-9]\d*\z/)

      sequence.to_i
    end
  end
end
