# frozen_string_literal: true

module QueuePulse
  module Notifiers
    # Collects delivered alerts in memory. For use in tests and local dev.
    class Test < Base
      attr_reader :delivered

      def initialize
        super()
        @delivered = []
      end

      def deliver(alerts)
        @delivered.concat(alerts)
      end

      def clear
        @delivered.clear
      end
    end
  end
end
