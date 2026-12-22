# frozen_string_literal: true

module RecordingStudioLists
  module AddToListModal
    def add_to_list_modal
      @modal = add_to_list_modal_assigns
      render :add_to_list_modal, layout: false
    rescue RecordingStudio::Lists::MissingTarget
      head :not_found
    end

    private

    def add_to_list_modal_assigns
      sequence = menu_sequence
      return_path = safe_return_path
      sign_in_url = safe_sign_in_url
      recording_id = params[:recording_id].to_s
      return signed_out_modal_payload(sequence, return_path, sign_in_url, recording_id) if current_actor.blank?

      ready_modal_payload(menu_target_recording, sequence, return_path, sign_in_url)
    end

    def signed_out_modal_payload(sequence, return_path, sign_in_url, recording_id)
      {
        state: :signed_out,
        sign_in_url: sign_in_url,
        rows: [],
        new_list_href: nil,
        recording_id: recording_id,
        return_to: return_path,
        sequence:,
        frame_id: helpers.add_to_list_modal_frame_id(sequence, recording_id)
      }
    end

    def ready_modal_payload(target, sequence, return_path, sign_in_url)
      state = modal_state(target)
      rows = state == :ready ? modal_rows(target, sequence) : []
      {
        state:, sign_in_url:, rows:,
        new_list_href: helpers.add_to_list_menu_new_href(target, return_path),
        recording_id: target.id, return_to: return_path, sequence:,
        frame_id: helpers.add_to_list_modal_frame_id(sequence, target.id)
      }
    end

    def modal_state(target)
      return :signed_out if current_actor.blank?
      return :no_workspace if editable_workspace.blank?
      return :unreadable unless RecordingStudioLists::TargetReadable.allowed?(
        recording: target, actor: current_actor
      )

      :ready
    end

    def modal_rows(target, sequence)
      place = editable_workspace
      return [] if place.blank?

      helpers.add_to_list_menu_rows(lists_for(place, minimum_role: :edit), target, sequence)
    end

    def editable_workspace
      place = current_root_recording if respond_to?(:current_root_recording)
      return unless place&.persisted?
      return unless RecordingStudioAccessible.authorized?(actor: current_actor, recording: place, role: :edit)

      place
    end

    def safe_sign_in_url
      RecordingStudio::Lists::SafeUrl.sanitize(params[:sign_in_url], allowed_host: request.host)
    end
  end

  module AddToListMenu
    extend ActiveSupport::Concern
    include AddToListModal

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
      ensure_menu_target_readable!(target)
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

    def ensure_menu_target_readable!(target)
      return if RecordingStudioLists::TargetReadable.allowed?(recording: target, actor: current_actor)

      raise RecordingStudio::Lists::MissingTarget
    end

    def menu_sequence
      sequence = params[:sequence].to_s
      raise RecordingStudio::Lists::MissingTarget unless sequence.match?(/\A[1-9]\d*\z/)

      sequence.to_i
    end
  end
end
