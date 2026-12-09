# frozen_string_literal: true

module RecordingStudioLists
  class AddToListChoice
    def self.html(view, row)
      new(view, row).html
    end

    def initialize(view, row)
      @view = view
      @row = row
    end

    def html
      item = FlatPack::Button::DropdownItem::Component.new(**item_keywords)
      item.plain_actions = true
      mark(@view.render(item))
    end

    private

    def item_keywords
      keywords = {
        text: @row[:name],
        icon: "check",
        icon_position: :end,
        keep_open: true,
        type: "button"
      }
      keywords[:form] = @row[:form_id] unless @row[:disabled]
      keywords[:disabled] = true if @row[:disabled]
      keywords
    end

    def mark(html)
      html.sub("<svg", "<svg #{check_marker}").html_safe
    end

    def check_marker
      marker = "data-recording-studio-lists--add-to-list-target=\"check\""
      marker = "hidden #{marker}" unless @row[:member]
      marker
    end
  end
end
