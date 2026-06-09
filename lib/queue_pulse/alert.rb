# frozen_string_literal: true

module QueuePulse
  # An immutable description of something worth notifying about.
  #
  # fingerprint is the dedupe/cooldown key: alerts sharing a fingerprint are
  # considered "the same ongoing condition" and are rate-limited together.
  class Alert
    SEVERITIES = %i[info warning critical].freeze

    attr_reader :type, :severity, :title, :message, :context, :fingerprint

    def initialize(type:, severity:, title:, message:, fingerprint:, context: {})
      @type = type.to_sym
      @severity = severity.to_sym
      unless SEVERITIES.include?(@severity)
        raise ArgumentError, "severity must be one of #{SEVERITIES.inspect}"
      end

      @title = title
      @message = message
      @context = context.freeze
      @fingerprint = fingerprint
      freeze
    end

    def to_h
      {
        type: type,
        severity: severity,
        title: title,
        message: message,
        context: context,
        fingerprint: fingerprint
      }
    end

    SEVERITY_EMOJI = { info: "🔵", warning: "🟠", critical: "🔴" }.freeze

    def emoji
      SEVERITY_EMOJI.fetch(severity, "⚪️")
    end
  end
end
