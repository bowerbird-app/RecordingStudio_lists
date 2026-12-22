# frozen_string_literal: true

module RecordingStudioLists
  class AddToListModalLocals
    def self.build(view, target, options, sequence)
      new(view, target, options, sequence).to_h
    end

    def self.frame_id(sequence, recording_id)
      "add-to-list-modal-frame-#{sequence}-#{recording_id}"
    end

    def self.modal_id(sequence, recording_id)
      "add-to-list-modal-#{sequence}-#{recording_id}"
    end

    def initialize(view, target, options, sequence)
      @view = view
      @target = target
      @options = options
      @sequence = sequence
    end

    def to_h
      {
        trigger: trigger,
        recording_id: @target.id,
        return_to: return_path,
        sequence: @sequence,
        frame_id: frame_id,
        modal_id: modal_id,
        modal_src: modal_src,
        mcp: false
      }
    end

    private

    def trigger
      payload = AddToListTrigger.new(@options).to_h
      attributes = payload.fetch(:trigger_attributes, {}).except(:type)
      payload.slice(:text, :icon, :style, :size, :icon_only, :round, :icon_variant).merge(
        type: "button",
        **attributes
      )
    end

    def return_path
      @return_path ||= @view.send(:add_to_list_return_path, @options[:return_to])
    end

    def sign_in_url
      @sign_in_url ||= RecordingStudio::Lists::SafeUrl.sanitize(@options[:sign_in_url])
    end

    def frame_id
      self.class.frame_id(@sequence, @target.id)
    end

    def modal_id
      self.class.modal_id(@sequence, @target.id)
    end

    def modal_src
      query = { recording_id: @target.id, sequence: @sequence }
      query[:return_to] = return_path if return_path.present?
      query[:sign_in_url] = sign_in_url if sign_in_url.present?
      @view.recording_studio_lists.add_to_list_modal_lists_path(query)
    end
  end
end
