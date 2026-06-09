# frozen_string_literal: true

module QueuePulse
  module Notifiers
    # Sends a plain-text digest email via ActionMailer. Body building is
    # separated for testing. Requires ActionMailer to be configured in the host
    # app (Requirements US-6.4).
    class Email < Base
      def initialize(to:, from: "queue_pulse@localhost", subject_prefix: "[QueuePulse]")
        super()
        @to = to
        @from = from
        @subject_prefix = subject_prefix
      end

      def deliver(alerts)
        return if alerts.empty?

        unless defined?(ActionMailer::Base)
          logger.warn("[QueuePulse] Email notifier requires ActionMailer; skipping #{alerts.size} alert(s)")
          return
        end

        mail = ActionMailer::Base.mail(
          to: @to,
          from: @from,
          subject: subject(alerts),
          body: body(alerts)
        )
        mail.deliver_now
      end

      def subject(alerts)
        if alerts.size == 1
          "#{@subject_prefix} #{alerts.first.title}"
        else
          "#{@subject_prefix} #{alerts.size} alerts"
        end
      end

      def body(alerts)
        alerts.map do |alert|
          lines = ["#{alert.emoji} #{alert.title}", alert.message]
          alert.context.each { |k, v| lines << "  #{k}: #{v}" }
          lines.join("\n")
        end.join("\n\n")
      end
    end
  end
end
