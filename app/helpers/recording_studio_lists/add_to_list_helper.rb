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
      place = add_to_list_parent(options[:parent])
      return if target.nil? || place.nil?

      render_add_to_list(target, place, options)
    rescue RecordingStudio::Lists::Error
      nil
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
      candidate = return_to.presence || request&.fullpath
      RecordingStudio::Lists::InternalPath.sanitize(candidate)
    end

    def add_to_list_rows(lists, recording)
      sequence = next_add_to_list_sequence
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
      render("recording_studio_lists/add_to_list", **add_to_list_locals(target, place, options))
    end

    def checked_add_to_list_options(**)
      options = add_to_list_options(**)
      if options[:icon_only] && options[:show_chevron] == true
        raise ArgumentError, "Icon-only dropdowns hide the chevron. Omit show_chevron or pass false."
      end

      options
    end

    def add_to_list_mode(value)
      mode_name = value.to_s.to_sym
      return mode_name if %i[web mcp].include?(mode_name)

      raise ArgumentError, "mode must be :web or :mcp"
    end

    def render_mcp_add_to_list(options)
      render("recording_studio_lists/add_to_list", **mcp_add_to_list_locals(options))
    end

    def mcp_add_to_list_locals(options)
      rows = mcp_preview_rows(options[:rows])
      {
        trigger: AddToListTrigger.new(
          options,
          view: self,
          mcp: true,
          pressed: rows.any? { |row| row[:member] }
        ).to_h,
        rows: rows,
        new_list_href: "#",
        recording_id: nil,
        return_to: nil,
        mcp: true
      }
    end

    def mcp_preview_rows(rows)
      return [] if rows.nil?
      raise ArgumentError, "rows must be a list" unless rows.is_a?(Array)

      sequence = next_add_to_list_sequence
      rows.map.with_index { |row, index| mcp_preview_row(row, sequence, index) }
    end

    def mcp_preview_row(row, sequence, index)
      fields = row.to_h.symbolize_keys
      contains = mcp_preview_contains(fields[:contains])
      {
        name: fields.fetch(:name).to_s,
        add_url: "#",
        remove_url: "#",
        form_id: "add-to-list-#{sequence}-#{index}",
        member: contains == true,
        disabled: contains.nil?
      }
    end

    def mcp_preview_contains(value)
      return value if value == true || value == false || value.nil?

      raise ArgumentError, "contains must be true, false, or nil"
    end

    def add_to_list_locals(target, place, options)
      return_path = add_to_list_return_path(options[:return_to])
      {
        trigger: AddToListTrigger.new(options).to_h,
        rows: add_to_list_rows(add_to_list_accessible_lists(place), target),
        new_list_href: add_to_list_new_href(target, return_path),
        recording_id: target.id,
        return_to: return_path,
        mcp: false
      }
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
      rows: nil
    )
      {
        text:, icon:, icon_variant:, style:, size:, show_chevron:, icon_only:, round:,
        placement:, parent:, return_to:, mode:, rows:
      }
    end

    def next_add_to_list_sequence
      @recording_studio_add_to_list_sequence = @recording_studio_add_to_list_sequence.to_i + 1
    end
  end
end
