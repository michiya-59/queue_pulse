# frozen_string_literal: true

module QueuePulse
  module Checks
    # Alerts when no worker/dispatcher process has a fresh heartbeat — meaning
    # nothing is processing jobs. Critical, because the queue silently stops.
    # (Requirements US-5.) Only fires when at least one process was ever
    # registered, to avoid false alarms before the first boot.
    class WorkerLiveness < Base
      def call
        return [] if source.total_process_count.to_i.zero?

        live = source.live_process_count(heartbeat_within: config.worker_heartbeat_threshold)
        return [] if live.positive?

        alert = with_cooldown("workers_down") { workers_down_alert }
        Array(alert)
      end

      private

      def workers_down_alert
        Alert.new(
          type: :workers_down,
          severity: :critical,
          title: "No live Solid Queue workers#{env_suffix}",
          message: "No worker/dispatcher has sent a heartbeat in the last " \
                   "#{config.worker_heartbeat_threshold}s. Background jobs are NOT being processed.",
          fingerprint: "workers_down",
          context: { heartbeat_threshold: config.worker_heartbeat_threshold }
        )
      end
    end
  end
end
