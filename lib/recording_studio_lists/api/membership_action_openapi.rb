# frozen_string_literal: true

module RecordingStudioLists
  module Api
    module MembershipActionOpenapi
      LIST_EXAMPLE = {
        id: "7c9e6679-7425-40de-944b-e07fc1f90ae7",
        type: "RecordingStudio::Lists::List",
        parent_id: "3fa85f64-5717-4562-b3fc-2c963f66afa6",
        root_id: "3fa85f64-5717-4562-b3fc-2c963f66afa6",
        created_at: "2026-11-18T15:04:05Z",
        updated_at: "2026-11-18T15:04:05Z",
        name: "Q3 launch coverage",
        description: "Stories to keep"
      }.freeze

      RECORD_EXAMPLE = {
        id: "6ba7b810-9dad-11d1-80b4-00c04fd430c8",
        type: "Page"
      }.freeze

      RECORDS_EXAMPLE = { records: [RECORD_EXAMPLE] }.freeze

      LIST_SCHEMA = {
        type: "object",
        description: "The list.",
        properties: {
          id: { type: "string", description: "The list recording id." },
          type: { type: "string", description: "The list recordable type." },
          parent_id: {
            type: "string", nullable: true,
            description: "The id of the record that holds this list."
          },
          root_id: { type: "string", description: "The workspace id." },
          created_at: { type: "string", format: "date-time", description: "When the list was created." },
          updated_at: { type: "string", format: "date-time", description: "When the list last changed." },
          name: { type: "string", description: "The list name." },
          description: { type: "string", nullable: true, description: "The note on the list. Empty is null." }
        },
        required: %w[id type parent_id root_id created_at updated_at name description],
        additionalProperties: true,
        example: LIST_EXAMPLE
      }.freeze

      module_function

      def list_schema(contains:)
        LIST_SCHEMA.merge(
          properties: LIST_SCHEMA[:properties].merge(
            contains: {
              type: "boolean",
              description: ToolCopy::MEMBERSHIP_CONTAINS
            }
          ),
          required: LIST_SCHEMA[:required] + %w[contains],
          example: LIST_EXAMPLE.merge(contains: contains)
        )
      end

      RECORDS_SCHEMA = {
        type: "object",
        description: "Recordings as id and type.",
        properties: {
          records: {
            type: "array",
            description: "One row per recording.",
            items: {
              type: "object",
              properties: {
                id: { type: "string", description: "The recording id." },
                type: { type: "string", description: "The recordable type." }
              },
              required: %w[id type],
              additionalProperties: true
            }
          }
        },
        required: %w[records],
        additionalProperties: true,
        example: RECORDS_EXAMPLE
      }.freeze

      def documented(openapi, description, schema)
        media = { schema: schema, example: schema.fetch(:example) }
        openapi[:responses] = { "200" => { description: description, content: { "application/json" => media } } }
        openapi
      end
    end
  end
end
