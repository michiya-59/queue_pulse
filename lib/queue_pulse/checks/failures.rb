# frozen_string_literal: true

module QueuePulse
  module Checks
    # Detects newly failed jobs since the last pass using a high-water mark on
    # solid_queue_failed_executions.id. On first ever run it establishes the
    # baseline silently (so installing the gem doesn't replay history).
    # Above failure_burst_threshold it collapses into a single summary alert.
    # (Requirements US-2.)
    class Failures < Base
      def call
        hwm = state.failed_high_water_mark

        if hwm.nil?
          baseline = source.max_failed_execution_id || 0
          state.set_failed_high_water_mark(baseline)
          return []
        end

        burst = config.failure_burst_threshold
        recent = source.failed_executions_since(hwm, limit: burst + 1)
        return [] if recent.empty?

        new_hwm = recent.map(&:id).max

        if recent.size > burst
          total = source.failed_count_since(hwm)
          state.set_failed_high_water_mark(source.max_failed_execution_id || new_hwm)
          [burst_alert(total)]
        else
          state.set_failed_high_water_mark(new_hwm)
          recent.map { |f| failure_alert(f) }
        end
      end

      private

      def failure_alert(failure)
        Alert.new(
          type: :job_failed,
          severity: :critical,
          title: "Job failed: #{failure.job_class}#{env_suffix}",
          message: "#{failure.job_class} on queue \"#{failure.queue_name}\" failed: #{failure.error_message}",
          fingerprint: "job_failed:#{failure.id}",
          context: {
            job_class: failure.job_class,
            queue_name: failure.queue_name,
            error: failure.error_message,
            failed_at: failure.failed_at
          }
        )
      end

      def burst_alert(total)
        Alert.new(
          type: :job_failure_burst,
          severity: :critical,
          title: "#{total} jobs failed#{env_suffix}",
          message: "#{total} background jobs failed since the last check. " \
                   "Open Solid Queue / Mission Control to inspect.",
          fingerprint: "job_failure_burst",
          context: { count: total }
        )
      end
    end
  end
end
