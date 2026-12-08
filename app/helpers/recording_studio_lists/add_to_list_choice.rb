# frozen_string_literal: true

module RecordingStudioLists
  class AddToListChoice
    def self.html(view, row, attributes: nil, name_field: nil, check: nil)
      new(view, row, attributes: attributes, name_field: name_field, check: check).html
    end

    def initialize(view, row, attributes: nil, name_field: nil, check: nil)
      @view = view
      @row = row
      @attributes = attributes
      @name_field = name_field
      @check = check
    end

    def html
      item = FlatPack::Button::DropdownItem::Component.new(**item_keywords)
      item.plain_actions = true
      mark(bind_name(@view.render(item)))
    end

    private

    def item_keywords
      keywords = {
        text: @row[:name],
        icon: "check",
        icon_position: :end,
        keep_open: true,
        form: @row[:form_id],
        type: "button"
      }
      keywords[:disabled] = true if @row[:disabled]
      keywords.merge(html_keywords)
    end

    def html_keywords
      return {} if @attributes.blank?

      @attributes.transform_keys(&:to_sym)
    end

    def bind_name(html)
      return html if @name_field.blank?

      html.sub("<span", %(<span #{@name_field}="name"))
    end

    def mark(html)
      html.sub("<svg", "<svg #{check_marker}").html_safe
    end

    def check_marker
      return @check if @check.present?

      marker = "data-recording-studio-lists--add-to-list-target=\"check\""
      marker = "hidden #{marker}" unless @row[:member]
      marker
    end
  end
end
