# frozen_string_literal: true

module QueuePulse
  module Checks
    # Alerts on jobs that have been claimed (running) longer than
    # stuck_job_threshold. Cooldown is per job_id so each stuck job alerts once
    # per window. (Requirements US-4.)
    class StuckJobs < Base
      def call
        threshold = config.stuck_job_threshold
        now = source.now

        source.stuck_claimed_executions(older_than: threshold).filter_map do |claimed|
          running = (now - claimed.claimed_at).to_i

          with_cooldown("stuck_job:#{claimed.job_id}") do
            stuck_alert(claimed, running)
          end
        end
      end

      private

      def stuck_alert(claimed, running)
        Alert.new(
          type: :stuck_job,
          severity: :warning,
          title: "Job stuck: #{claimed.job_class}#{env_suffix}",
          message: "#{claimed.job_class} on \"#{claimed.queue_name}\" has been running #{running}s " \
                   "(threshold #{config.stuck_job_threshold}s). It may be hung.",
          fingerprint: "stuck_job:#{claimed.job_id}",
          context: {
            job_id: claimed.job_id,
            job_class: claimed.job_class,
            queue_name: claimed.queue_name,
            running_seconds: running
          }
        )
      end
    end
  end
end
