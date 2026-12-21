# frozen_string_literal: true

module RecordingStudioLists
  class AddToListWebLocals
    def self.build(view, target, place, options, sequence)
      new(view, target, place, options, sequence).to_h
    end

    def initialize(view, target, place, options, sequence)
      @view = view
      @target = target
      @place = place
      @options = options
      @sequence = sequence
    end

    def to_h
      menu_locals.merge(trigger_locals)
    end

    def self.frame_id(sequence, recording_id)
      "add-to-list-menu-frame-#{sequence}-#{recording_id}"
    end

    private

    def trigger_locals
      {
        trigger: AddToListTrigger.new(@options, view: @view, pressed: saved?).to_h,
        saved: saved?,
        lazy: true,
        mcp: false
      }
    end

    def menu_locals
      {
        rows: [],
        new_list_href: new_list_href,
        recording_id: @target.id,
        return_to: return_path,
        sequence: @sequence,
        frame_id: frame_id,
        menu_src: menu_src
      }
    end

    def saved?
      lists = @view.send(:add_to_list_accessible_lists, @place)
      @view.send(:add_to_list_saved?, lists, @target)
    end

    def return_path
      @return_path ||= @view.send(:add_to_list_return_path, @options[:return_to])
    end

    def new_list_href
      @view.send(:add_to_list_new_href, @target, return_path)
    end

    def frame_id
      self.class.frame_id(@sequence, @target.id)
    end

    def menu_src
      query = { recording_id: @target.id, sequence: @sequence, parent_id: @place.id }
      query[:return_to] = return_path if return_path.present?
      @view.recording_studio_lists.add_to_list_menu_lists_path(query)
    end
  end
end
