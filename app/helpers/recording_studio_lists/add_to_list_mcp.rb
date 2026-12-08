# frozen_string_literal: true

require "json"

module RecordingStudioLists
  # MCP UI markup for the add-to-list picker.
  # Attribute names live only in Attributes. A 0.12.0 re-pin edits this file.
  #
  # Assumed. recording_studio_mcp_ui main is 0.11.0 and has no open pull request
  # for these names. 0.11.0 already ships data-mcp-call, data-mcp-args,
  # data-mcp-pressed, data-mcp-list-field, data-mcp-list-empty, data-mcp-form,
  # and data-mcp-field. The names below are the 0.12.0 pieces this picker needs:
  # arguments taken from the open record, a result that does not replace that
  # record, and pressed read from a path.
  module AddToListMcp
    module Attributes
      LOAD = "data-mcp-load"
      CALL = "data-mcp-call"
      CALL_PRESSED = "data-mcp-call-pressed"
      ARGS_FIELD = "data-mcp-args-field"
      RESULT = "data-mcp-result"
      KEEP = "keep"
      PRESSED = "data-mcp-pressed"
      PRESSED_FIELD = "data-mcp-pressed-field"
      LIST_FIELD = "data-mcp-list-field"
      LIST_EMPTY = "data-mcp-list-empty"
      CALL_WHEN = "data-mcp-call-when"
      READY = "ready"
      FIELD = "data-mcp-field"
      FORM = "data-mcp-form"
      THEN = "data-mcp-then"
      TEXT = "data-mcp-text"
    end

    # "$." is the open record. A bare path is the current list row.
    OPEN_RECORD = "$."
    RECORDING_ID = "#{OPEN_RECORD}id".freeze
    ROOT_ID = "#{OPEN_RECORD}root_id".freeze
    ROW_PRESSED = "contains"
    HEART_PRESSED = "records.contains"
    LIST_KEY = "records"

    RECORDING_ARGS = { "recording_id" => RECORDING_ID }.freeze
    MEMBER_ARGS = { "id" => "id", "recording_id" => RECORDING_ID }.freeze
    CREATE_ARGS = { "parent_id" => ROOT_ID }.freeze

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

    class Picker
      def initialize(rows)
        @rows = rows
      end

      attr_reader :rows

      def pressed?
        rows.any?(&:member?)
      end

      def heart_icon_variant(icon)
        return unless icon.to_s == "heart"

        pressed? ? :solid : :outline
      end

      def root_attributes
        tag_attributes(
          Attributes::LOAD => tool("list_lists"),
          Attributes::ARGS_FIELD => json(RECORDING_ARGS),
          Attributes::RESULT => Attributes::KEEP,
          Attributes::CALL_WHEN => Attributes::READY
        )
      end

      def heart_attributes
        state = pressed? ? "true" : "false"
        tag_attributes(
          Attributes::PRESSED_FIELD => HEART_PRESSED,
          Attributes::PRESSED => state
        ).merge(aria: { pressed: state })
      end

      def template_attributes
        tag_attributes(Attributes::LIST_FIELD => LIST_KEY)
      end

      def template_choice
        { name: "", member: false }
      end

      def template_button_attributes
        toggle_attributes
      end

      def row_button_attributes(row)
        return {} unless row.editable?

        toggle_attributes.merge(
          Attributes::PRESSED => (row.member? ? "true" : "false"),
          aria: { pressed: (row.member? ? "true" : "false") }
        )
      end

      def empty_attributes
        attributes = tag_attributes(Attributes::LIST_EMPTY => "")
        attributes[:hidden] = true if rows.any?
        attributes
      end

      def create_form_attributes
        tag_attributes(
          Attributes::FORM => tool("create_list"),
          Attributes::ARGS_FIELD => json(CREATE_ARGS),
          Attributes::RESULT => Attributes::KEEP,
          Attributes::THEN => tool("list_lists")
        ).merge(
          class: "flex flex-col items-start gap-2",
          data: { turbo: false }
        )
      end

      def name_attribute
        Attributes::TEXT
      end

      def pressed_field_name
        Attributes::PRESSED_FIELD
      end

      def name_field_attribute
        tag_attributes(Attributes::FIELD => "name")
      end

      def merge_trigger(trigger)
        extra = heart_attributes
        aria = extra.delete(:aria) || {}
        attributes = trigger[:trigger_attributes]
        attributes[:aria] = (attributes[:aria] || {}).merge(aria)
        attributes.merge!(extra)
        trigger
      end

      private

      def toggle_attributes
        tag_attributes(
          Attributes::CALL => tool("add_to_list"),
          Attributes::CALL_PRESSED => tool("remove_from_list"),
          Attributes::ARGS_FIELD => json(MEMBER_ARGS),
          Attributes::RESULT => Attributes::KEEP,
          Attributes::THEN => tool("list_lists"),
          Attributes::PRESSED_FIELD => ROW_PRESSED
        )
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

    def picker(rows:)
      Picker.new(normalize_rows(rows))
    end

    def mode(value)
      mode_name = value.to_s.to_sym
      return mode_name if %i[web mcp].include?(mode_name)

      raise ArgumentError, "mode must be :web or :mcp"
    end

    def locals(options)
      picker = picker(rows: options[:rows])
      {
        mcp: true,
        picker: picker,
        trigger: picker.merge_trigger(AddToListTrigger.new(trigger_options(options, picker)).to_h)
      }
    end

    def trigger_options(options, picker)
      return options unless options[:icon_variant].nil?

      variant = picker.heart_icon_variant(options[:icon])
      return options if variant.nil?

      options.merge(icon_variant: variant)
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
