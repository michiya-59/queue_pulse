# frozen_string_literal: true

module QueuePulse
  module Checks
    # Alerts when the oldest ready job in a queue has been waiting longer than
    # queue_latency_threshold — i.e. work is backing up before users feel it.
    # Cooldown is per-queue. (Requirements US-3.1, US-3.3, US-3.4.)
    class QueueLatency < Base
      def call
        threshold = config.queue_latency_threshold
        now = source.now

        source.queue_stats.filter_map do |stat|
          next unless stat.oldest_enqueued_at

          latency = (now - stat.oldest_enqueued_at).to_i
          next if latency < threshold

          with_cooldown("queue_latency:#{stat.queue_name}") do
            latency_alert(stat, latency)
          end
        end
      end

      private

      def latency_alert(stat, latency)
        Alert.new(
          type: :queue_latency,
          severity: :warning,
          title: "Queue \"#{stat.queue_name}\" is delayed#{env_suffix}",
          message: "Oldest job in \"#{stat.queue_name}\" has waited #{latency}s " \
                   "(threshold #{config.queue_latency_threshold}s), #{stat.depth} jobs waiting.",
          fingerprint: "queue_latency:#{stat.queue_name}",
          context: { queue_name: stat.queue_name, latency_seconds: latency, depth: stat.depth }
        )
      end
    end
  end
end
