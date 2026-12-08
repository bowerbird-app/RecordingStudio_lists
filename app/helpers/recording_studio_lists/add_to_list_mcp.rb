# frozen_string_literal: true

require "json"

module RecordingStudioLists
  # Markup for mcp_ui 0.12.0. Attribute names live only in Attributes.
  #
  # A row calls add_to_list. That release gives a control one data-mcp-call,
  # so remove_from_list is not bound. create_list sends the name field only:
  # form submit does not resolve data-mcp-args or data-mcp-result.
  # The filled heart ships in mcp_ui 0.13.0. This menu does not swap the icon.
  module AddToListMcp
    module Attributes
      LOAD = "data-mcp-load"
      CALL = "data-mcp-call"
      ARGS = "data-mcp-args"
      RESULT = "data-mcp-result"
      LOCAL = "local"
      PRESSED = "data-mcp-pressed"
      PRESSED_PATH = "data-mcp-pressed-path"
      LIST_FIELD = "data-mcp-list-field"
      LIST_EMPTY = "data-mcp-list-empty"
      FIELD = "data-mcp-field"
      FORM = "data-mcp-form"
      TEXT = "data-mcp-text"
    end

    RECORDING_ID = "$record.id"
    ROW_ID = "$item.id"
    ROW_PRESSED = "contains"
    LIST_KEY = "records"

    RECORDING_ARGS = { "recording_id" => RECORDING_ID }.freeze
    MEMBER_ARGS = { "id" => ROW_ID, "recording_id" => RECORDING_ID }.freeze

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

      def root_attributes
        tag_attributes(
          Attributes::LOAD => tool("list_lists"),
          Attributes::ARGS => json(RECORDING_ARGS)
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

        call_attributes.merge(pressed_attributes(row))
      end

      def empty_attributes
        attributes = tag_attributes(Attributes::LIST_EMPTY => "")
        attributes[:hidden] = true if rows.any?
        attributes
      end

      def create_form_attributes
        tag_attributes(Attributes::FORM => tool("create_list")).merge(
          class: "flex flex-col items-start gap-2",
          data: { turbo: false }
        )
      end

      def name_attribute
        Attributes::TEXT
      end

      def name_field_attribute
        tag_attributes(Attributes::FIELD => "name")
      end

      private

      def call_attributes
        tag_attributes(
          Attributes::CALL => tool("add_to_list"),
          Attributes::ARGS => json(MEMBER_ARGS),
          Attributes::RESULT => Attributes::LOCAL,
          Attributes::PRESSED_PATH => ROW_PRESSED
        )
      end

      def pressed_attributes(row)
        state = row.member? ? "true" : "false"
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

    def picker(rows:)
      Picker.new(normalize_rows(rows))
    end

    def mode(value)
      mode_name = value.to_s.to_sym
      return mode_name if %i[web mcp].include?(mode_name)

      raise ArgumentError, "mode must be :web or :mcp"
    end

    def locals(options)
      {
        mcp: true,
        picker: picker(rows: options[:rows]),
        trigger: AddToListTrigger.new(options).to_h
      }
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
