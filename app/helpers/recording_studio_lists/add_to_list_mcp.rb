# frozen_string_literal: true

require "json"

module RecordingStudioLists
  # Markup for mcp_ui 0.13.0. Attribute names live only in Attributes.
  module AddToListMcp
    module Attributes
      LOAD = "data-mcp-load"
      CALL = "data-mcp-call"
      CALL_PRESSED = "data-mcp-call-pressed"
      ARGS = "data-mcp-args"
      ARGS_PRESSED = "data-mcp-args-pressed"
      RESULT = "data-mcp-result"
      LOCAL = "local"
      REFRESH = "data-mcp-refresh"
      PRESSED = "data-mcp-pressed"
      PRESSED_PATH = "data-mcp-pressed-path"
      PRESSED_ANY = "data-mcp-pressed-any"
      PRESSED_SHOW = "data-mcp-pressed-show"
      REGION = "data-mcp-region"
      LIST_FIELD = "data-mcp-list-field"
      LIST_EMPTY = "data-mcp-list-empty"
      FIELD = "data-mcp-field"
      FORM = "data-mcp-form"
      RESET_ON_SUCCESS = "data-mcp-reset-on-success"
      TEXT = "data-mcp-text"
    end

    RECORDING_ID = "$record.id"
    ROW_ID = "$item.id"
    ROW_PRESSED = "contains"
    LIST_KEY = "records"
    PRESSED_OFF = "off"
    PRESSED_ON = "on"

    RECORDING_ARGS = { "recording_id" => RECORDING_ID }.freeze
    MEMBER_ARGS = { "id" => ROW_ID, "recording_id" => RECORDING_ID }.freeze
    CREATE_SUMMARY_CLASSES = [
      "flex items-center gap-[var(--dropdown-item-gap)]",
      "w-full",
      "px-[var(--dropdown-item-padding-x)] py-[var(--dropdown-item-padding-y)]",
      "text-sm",
      "text-left",
      "rounded-[var(--dropdown-item-radius)]",
      "text-[var(--surface-content-color)]",
      "hover:bg-[var(--surface-muted-background-color)]",
      "cursor-pointer"
    ].join(" ").freeze
    CREATE_FORM_CLASSES = [
      "flex flex-col items-start gap-2",
      "px-[var(--dropdown-item-padding-x)] py-[var(--dropdown-item-padding-y)]"
    ].join(" ").freeze

    Row = Struct.new(:name, :contains, keyword_init: true) do
      def member?
        contains == true
      end

      def editable?
        [true, false].include?(contains)
      end

      def choice
        { name: name, member: member?, disabled: !editable? }
      end
    end

    class Icons
      def initialize(view)
        @view = view
      end

      def apply(trigger)
        icon = trigger[:icon]
        return trigger if icon.blank? || icon.to_s.include?("<svg")

        trigger.merge(icon: pair(icon))
      end

      private

      def pair(name)
        markup = @view.safe_join([
                                   icon(name, :outline, PRESSED_OFF),
                                   icon(name, :solid, PRESSED_ON)
                                 ])
        # Development annotates the render with comments. Flatpack only treats a
        # string as an icon when it starts with <svg.
        markup.to_s.gsub(/<!--.*?-->/m, "").strip.html_safe
      end

      def icon(name, variant, show)
        @view.render(FlatPack::Shared::IconComponent.new(
                       name: name.to_s,
                       variant: variant,
                       class: "fp-button-icon",
                       **{ Attributes::PRESSED_SHOW.to_sym => show }
                     ))
      end
    end

    class Picker
      def initialize(rows, region:)
        @rows = rows
        @region = region
      end

      attr_reader :rows

      def load_attributes
        tag_attributes(
          Attributes::LOAD => tool("list_lists"),
          Attributes::ARGS => json(RECORDING_ARGS),
          Attributes::REGION => @region
        )
      end

      def template_attributes
        tag_attributes(Attributes::LIST_FIELD => LIST_KEY)
      end

      def template_choice
        { name: "", member: false }
      end

      def template_button_attributes
        call_attributes
      end

      def row_button_attributes(row)
        return {} unless row.editable?

        call_attributes.merge(pressed_attributes(row.member?))
      end

      def empty_attributes
        attributes = tag_attributes(Attributes::LIST_EMPTY => "")
        attributes[:hidden] = true if rows.any?
        attributes
      end

      def create_details_attributes
        {
          class: "fp-button-dropdown__form w-full",
          data: { flat_pack_dropdown_keep_open: true }
        }
      end

      def create_summary_attributes
        { class: CREATE_SUMMARY_CLASSES }
      end

      def create_form_attributes
        tag_attributes(
          Attributes::FORM => tool("create_list"),
          Attributes::RESULT => Attributes::LOCAL,
          Attributes::REFRESH => @region,
          Attributes::RESET_ON_SUCCESS => ""
        ).merge(
          class: CREATE_FORM_CLASSES,
          data: { turbo: false }
        )
      end

      def name_attribute
        Attributes::TEXT
      end

      def check_markup
        %(#{Attributes::PRESSED_SHOW}="#{PRESSED_ON}")
      end

      def name_field_attribute
        tag_attributes(Attributes::FIELD => "name")
      end

      def heart_attributes
        attributes = tag_attributes(Attributes::PRESSED_ANY => @region)
        return attributes unless rows.any?(&:member?)

        attributes.merge(pressed_attributes(true))
      end

      private

      def call_attributes
        tag_attributes(
          Attributes::CALL => tool("add_to_list"),
          Attributes::CALL_PRESSED => tool("remove_from_list"),
          Attributes::ARGS => json(MEMBER_ARGS),
          Attributes::ARGS_PRESSED => json(MEMBER_ARGS),
          Attributes::RESULT => Attributes::LOCAL,
          Attributes::REFRESH => @region,
          Attributes::PRESSED_PATH => ROW_PRESSED
        )
      end

      def pressed_attributes(member)
        state = member ? "true" : "false"
        tag_attributes(Attributes::PRESSED => state).merge(aria: { pressed: state })
      end

      def tag_attributes(pairs)
        pairs.transform_keys(&:to_sym)
      end

      def tool(name)
        AddToListMcp.tool(name)
      end

      def json(value)
        JSON.generate(value)
      end
    end

    module_function

    def tool(name)
      found = McpCopy::PUBLIC_TOOL_NAMES.find { |entry| entry == name.to_s }
      raise ArgumentError, "Unknown lists tool #{name}" if found.nil?

      found
    end

    def picker(rows:, region:)
      Picker.new(normalize_rows(rows), region: region)
    end

    def mode(value)
      mode_name = value.to_s.to_sym
      return mode_name if %i[web mcp].include?(mode_name)

      raise ArgumentError, "mode must be :web or :mcp"
    end

    def locals(options, region:)
      menu = picker(rows: options[:rows], region: region)
      {
        mcp: true,
        picker: menu,
        trigger: heart_trigger(options, menu)
      }
    end

    def heart_trigger(options, menu)
      trigger = AddToListTrigger.new(options).to_h
      attributes = trigger.fetch(:trigger_attributes).dup
      heart = menu.heart_attributes
      aria = [attributes[:aria], heart.delete(:aria)].compact.reduce { |left, right| left.merge(right) }
      attributes = attributes.merge(heart)
      attributes[:aria] = aria if aria.present?
      trigger.merge(trigger_attributes: attributes)
    end

    def normalize_rows(rows)
      return [] if rows.nil?
      raise ArgumentError, "rows must be a list" unless rows.is_a?(Array)

      rows.map { |row| build_row(row) }
    end

    def build_row(row)
      fields = row.to_h.symbolize_keys
      Row.new(name: fields.fetch(:name).to_s, contains: contains(fields[:contains]))
    end

    def contains(value)
      return value if value == true || value == false || value.nil?

      raise ArgumentError, "contains must be true, false, or nil"
    end
  end
end
