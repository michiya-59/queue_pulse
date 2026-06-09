# frozen_string_literal: true

module QueuePulse
  module Notifiers
    # Posts alerts to a Slack Incoming Webhook. Payload building is separated
    # from delivery so it can be unit-tested without the network.
    class Slack < Base
      def initialize(webhook_url:)
        super()
        @webhook_url = webhook_url
      end

      def deliver(alerts)
        return if alerts.empty?

        post_json(@webhook_url, payload(alerts))
      end

      # @return [Hash] the Slack message body for these alerts
      def payload(alerts)
        { blocks: alerts.flat_map { |alert| blocks_for(alert) } }
      end

      private

      def blocks_for(alert)
        detail = alert.context.map { |k, v| "*#{k}:* #{v}" }.join("\n")
        [
          {
            type: "section",
            text: { type: "mrkdwn", text: "#{alert.emoji} *#{alert.title}*\n#{alert.message}" }
          },
          ({ type: "context", elements: [{ type: "mrkdwn", text: detail }] } unless detail.empty?)
        ].compact
      end
    end
  end
end
