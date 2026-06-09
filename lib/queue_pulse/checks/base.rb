# frozen_string_literal: true

module QueuePulse
  module Checks
    # Checks are pure-ish: given (config, source, state) they return Alerts.
    # The only side effect they own is updating dedupe/cooldown state at the
    # moment they decide to emit (keeps cooldown logic next to the data that
    # produces it). Delivery is the Monitor's job.
    class Base
      def initialize(config, source, state)
        @config = config
        @source = source
        @state = state
      end

      # @return [Array<QueuePulse::Alert>]
      def call
        raise NotImplementedError
      end

      private

      attr_reader :config, :source, :state

      # Emit only if this fingerprint is outside its cooldown window, marking it
      # so it won't re-alert until the window passes (Requirements US-3.3/3.4).
      def with_cooldown(fingerprint)
        return nil if state.alerted_recently?(fingerprint)

        alert = yield
        state.mark_alerted(fingerprint, config.alert_cooldown) if alert
        alert
      end

      def env_suffix
        config.environment_label ? " [#{config.environment_label}]" : ""
      end
    end
  end
end
