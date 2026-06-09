# frozen_string_literal: true

module QueuePulse
  module Checks
    # Alerts when a queue's ready depth exceeds queue_depth_threshold.
    # Cooldown is per-queue. (Requirements US-3.2, US-3.3.)
    class QueueDepth < Base
      def call
        threshold = config.queue_depth_threshold

        source.queue_stats.filter_map do |stat|
          next if stat.depth < threshold

          with_cooldown("queue_depth:#{stat.queue_name}") do
            depth_alert(stat)
          end
        end
      end

      private

      def depth_alert(stat)
        Alert.new(
          type: :queue_depth,
          severity: :warning,
          title: "Queue \"#{stat.queue_name}\" is backing up#{env_suffix}",
          message: "\"#{stat.queue_name}\" has #{stat.depth} jobs waiting " \
                   "(threshold #{config.queue_depth_threshold}).",
          fingerprint: "queue_depth:#{stat.queue_name}",
          context: { queue_name: stat.queue_name, depth: stat.depth }
        )
      end
    end
  end
end
