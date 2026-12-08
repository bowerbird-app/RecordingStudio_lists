# frozen_string_literal: true

module RecordingStudioLists
  module Api
    # List index has no writable attributes, so the API lookup contract is empty.
    # MCP rejects tool inputs that are missing from that contract. This adds
    # recording_id for the List index only.
    module IndexInputContract
      def type_operation_input_contract(registration, operation)
        contract = super
        return contract unless list_index?(registration, operation)

        contract.merge(recording_id: index_recording_field)
      end

      def list_index?(registration, operation)
        operation.to_sym == :index && registration.recordable_type == Api::TYPE
      end

      def index_recording_field
        {
          type: :string,
          required: false,
          allow_blank: true,
          description: ToolCopy::INDEX_RECORDING_ID
        }
      end
      private :type_operation_input_contract, :list_index?, :index_recording_field
    end
  end
end
