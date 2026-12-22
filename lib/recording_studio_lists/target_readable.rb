# frozen_string_literal: true

module RecordingStudioLists
  module TargetReadable
    module_function

    def resolved_actor(actor)
      actor.presence || (Current.actor if defined?(Current))
    end

    def allowed?(recording:, actor: nil)
      return false if recording.blank?

      callable = RecordingStudioLists.configuration.target_readable
      return false unless callable.respond_to?(:call)

      callable.call(recording: recording, actor: resolved_actor(actor)) == true
    end

    def default
      lambda do |recording:, actor: nil, **|
        next false if recording.blank?

        actor = resolved_actor(actor)
        next false if actor.blank?

        RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: :view)
      end
    end
  end
end
