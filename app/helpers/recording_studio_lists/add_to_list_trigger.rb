# frozen_string_literal: true

module RecordingStudioLists
  # Keyword arguments for FlatPack::Button::Dropdown.
  # Defaults that older Flatpack rejects are left out.
  class AddToListTrigger
    def initialize(options, view: nil, mcp: false, pressed: false)
      @options = options
      @view = view
      @mcp = mcp
      @pressed = pressed
    end

    def to_h
      text = label
      @options.slice(:icon, :style, :size, :placement).merge(
        text: text,
        trigger_attributes: attributes(text)
      ).tap do |trigger|
        assign_optional(trigger)
        apply_card_heart(trigger)
      end
    end

    private

    def label
      text = @options[:text]
      return text.to_s unless @options[:icon_only] && text.blank?

      RecordingStudio.t("recording_studio.lists.add_to_list.icon_only")
    end

    def attributes(text)
      attributes = { type: "button" }
      attributes[:aria] = { label: RecordingStudio.t("recording_studio.lists.add_to_list.trigger") } if text.blank?
      attributes[:aria] = (attributes[:aria] || {}).merge(pressed: @pressed) if heart_pair?
      attributes
    end

    def assign_optional(trigger)
      # Nil lets Dropdown choose. Passing nil before Flatpack 0.1.276 hides the chevron.
      trigger[:show_chevron] = @options[:show_chevron] unless @options[:show_chevron].nil?
      # false is the Dropdown default. Passing it raises unknown keyword before 0.1.276.
      trigger[:icon_only] = @options[:icon_only] unless @options[:icon_only] == false
      trigger[:round] = @options[:round] unless @options[:round] == false
      trigger[:icon_variant] = @options[:icon_variant] unless @options[:icon_variant].nil?
    end

    def apply_card_heart(trigger)
      return unless heart_pair?

      icon = trigger[:icon]
      return if icon.blank? || icon.to_s.include?("<svg")

      trigger[:icon] = heart_pair(icon)
    end

    def heart_pair?
      return false unless @view
      return false unless @options[:icon_variant].nil?

      @options[:icon].present?
    end

    def heart_pair(name)
      markup = @view.safe_join([
                                 heart_icon(name, :outline, hidden: @pressed),
                                 heart_icon(name, :solid, hidden: !@pressed)
                               ])
      markup.to_s.gsub(/<!--.*?-->/m, "").strip.html_safe
    end

    def heart_icon(name, variant, hidden:)
      arguments = {
        name: name.to_s,
        variant: variant,
        class: "fp-button-icon",
        data: { recording_studio_lists_trigger: variant.to_s }
      }
      arguments[:hidden] = true if hidden
      @view.render(FlatPack::Shared::IconComponent.new(**arguments))
    end
  end
end
