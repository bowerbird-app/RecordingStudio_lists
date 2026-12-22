# frozen_string_literal: true

module RecordingStudioLists
  module AddToListHelper
    include AddToListAccess

    def add_to_list_choice(row)
      AddToListChoice.html(self, row)
    end

    def recording_studio_add_to_list(recording = nil, **)
      options = checked_add_to_list_options(**)
      return render_mcp_add_to_list(options) if add_to_list_mode(options[:mode]) == :mcp

      target = add_to_list_recording(recording)
      return if target.nil?
      return render_add_to_list_modal(target, options) if add_to_list_presentation(options[:presentation]) == :modal

      place = add_to_list_parent(options[:parent])
      return if place.nil?

      render_add_to_list(target, place, options)
    rescue RecordingStudio::Lists::Error
      nil
    end

    def recording_studio_preload_add_to_list(recordings, parent: nil)
      place = add_to_list_parent(parent)
      return if place.nil?

      lists = add_to_list_accessible_lists(place)
      RecordingStudio::Lists.preload_memberships(lists:, recordings:)
    end

    private

    def add_to_list_recording(recording)
      return recording if recording.is_a?(RecordingStudio::Recording) && recording.persisted?
      return if recording.blank?

      RecordingStudio::Recording.find_by(id: recording)
    end

    def add_to_list_parent(parent)
      return parent if parent.present?
      return current_root_recording if respond_to?(:current_root_recording)

      nil
    end

    def add_to_list_return_path(return_to)
      RecordingStudio::Lists::InternalPath.sanitize(return_to.presence || request&.fullpath)
    end

    def add_to_list_rows(lists, recording, sequence)
      member_ids = add_to_list_member_ids(lists, recording)
      lists.map { |list| add_to_list_row(list, recording, sequence, member_ids) }
    end

    def add_to_list_row(list, recording, sequence, member_ids)
      {
        name: list.name.to_s,
        add_url: recording_studio_lists.items_list_path(list),
        remove_url: recording_studio_lists.item_list_path(list, recording_id: recording.id),
        form_id: "add-to-list-#{sequence}-#{list.id}",
        member: member_ids.include?(list.id.to_s)
      }
    end

    # One lookup for every list under this parent that already holds the recording.
    def add_to_list_member_ids(lists, recording)
      RecordingStudio::Lists.member_list_ids(lists:, recording:)
    end

    def add_to_list_new_href(recording, return_path)
      query = { recording_id: recording.id }
      query[:return_to] = return_path if return_path.present?
      recording_studio_lists.new_list_path(query)
    end

    def render_add_to_list(target, place, options)
      locals = AddToListWebLocals.build(self, target, place, options, next_add_to_list_sequence)
      render("recording_studio_lists/add_to_list", **locals)
    end

    def checked_add_to_list_options(**)
      options = add_to_list_options(**)
      if options[:icon_only] && options[:show_chevron] == true
        raise ArgumentError, "Icon-only dropdowns hide the chevron. Omit show_chevron or pass false."
      end

      options
    end

    def render_add_to_list_modal(target, options)
      locals = AddToListModalLocals.build(self, target, options, next_add_to_list_sequence)
      render("recording_studio_lists/add_to_list_modal", **locals)
    end

    def render_mcp_add_to_list(options)
      render("recording_studio_lists/add_to_list", **AddToListMcpLocals.build(self, options, next_add_to_list_sequence))
    end

    # Each keyword is a button or menu setting on the public helper.
    def add_to_list_options( # rubocop:disable Metrics/ParameterLists
      text: RecordingStudio.t("recording_studio.lists.add_to_list.trigger"),
      icon: nil,
      style: :default,
      size: :md,
      show_chevron: nil, icon_only: false, round: false,
      placement: :bottom_left,
      parent: nil,
      return_to: nil,
      icon_variant: nil,
      mode: :web,
      rows: nil,
      presentation: :dropdown,
      sign_in_url: nil
    )
      {
        text:, icon:, icon_variant:, style:, size:, show_chevron:, icon_only:, round:,
        placement:, parent:, return_to:, mode:, rows:, presentation:, sign_in_url:
      }
    end

    def next_add_to_list_sequence
      @recording_studio_add_to_list_sequence = @recording_studio_add_to_list_sequence.to_i + 1
    end
  end
end
