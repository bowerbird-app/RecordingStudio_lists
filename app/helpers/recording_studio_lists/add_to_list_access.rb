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

    def add_to_list_saved?(lists, recording)
      add_to_list_member_ids(lists, recording).any?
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
  end
end
