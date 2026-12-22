# frozen_string_literal: true

module RecordingStudioLists
  module AddToListAccess
    private

    def add_to_list_accessible_lists(place)
      AccessibleLists.for(actor: add_to_list_actor, parent: place, minimum_role: :edit)
    end

    def add_to_list_actor
      Current.actor if defined?(Current)
    end

    def add_to_list_mode(value)
      mode_name = value.to_s.to_sym
      return mode_name if %i[web mcp].include?(mode_name)

      raise ArgumentError, "mode must be :web or :mcp"
    end

    def add_to_list_presentation(value)
      name = value.to_s.to_sym
      return name if %i[dropdown modal].include?(name)

      raise ArgumentError, "presentation must be :dropdown or :modal"
    end

    public

    def add_to_list_menu_rows(lists, recording, sequence)
      add_to_list_rows(lists, recording, sequence)
    end

    def add_to_list_menu_new_href(recording, return_path)
      add_to_list_new_href(recording, return_path)
    end

    def add_to_list_menu_frame_id(sequence, recording_id)
      AddToListWebLocals.frame_id(sequence, recording_id)
    end

    def add_to_list_modal_frame_id(sequence, recording_id)
      AddToListModalLocals.frame_id(sequence, recording_id)
    end
  end
end
