# frozen_string_literal: true

module RecordingStudioLists
  class AddToListMcpLocals
    KIT_RECORDING_ID = "$record.id"
    private_constant :KIT_RECORDING_ID

    def self.build(view, options, sequence)
      new(view, options, sequence).to_h
    end

    def initialize(view, options, sequence)
      @view = view
      @options = options
      @sequence = sequence
    end

    def to_h
      {
        trigger: trigger,
        rows: rows,
        new_list_href: nil,
        recording_id: KIT_RECORDING_ID,
        return_to: nil,
        sequence: @sequence,
        mcp: true,
        lazy: false
      }
    end

    private

    def trigger
      AddToListTrigger.new(@options, view: @view, mcp: true, pressed: member?).to_h
    end

    def member?
      rows.any? { |row| row[:member] }
    end

    def rows
      @rows ||= preview_rows(@options[:rows])
    end

    def preview_rows(raw)
      return [] if raw.nil?
      raise ArgumentError, "rows must be a list" unless raw.is_a?(Array)

      raw.map.with_index { |row, index| preview_row(row, index) }
    end

    def preview_row(row, index)
      fields = row.to_h.symbolize_keys
      contains = preview_contains(fields[:contains])
      {
        name: fields.fetch(:name).to_s,
        add_url: "#",
        remove_url: "#",
        form_id: "add-to-list-#{@sequence}-#{index}",
        member: contains == true,
        disabled: contains.nil?
      }
    end

    def preview_contains(value)
      return value if value == true || value == false || value.nil?

      raise ArgumentError, "contains must be true, false, or nil"
    end
  end
end
