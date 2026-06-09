# frozen_string_literal: true

module QueuePulse
  module Notifiers
    # Posts alerts as JSON to an arbitrary endpoint. Useful for piping into your
    # own systems, PagerDuty Events API, Discord, etc.
    class Webhook < Base
      def initialize(url:, headers: {})
        super()
        @url = url
        @headers = headers
      end

      def deliver(alerts)
        return if alerts.empty?

        post_json(@url, payload(alerts), headers: @headers)
      end

      def payload(alerts)
        {
          source: "queue_pulse",
          version: QueuePulse::VERSION,
          alerts: alerts.map(&:to_h)
        }
      end
    end
  end
end
