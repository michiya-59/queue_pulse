# frozen_string_literal: true

module QueuePulse
  class Source
    # Reads the real Solid Queue tables, read-only. All access goes through the
    # solid_queue gem's own ActiveRecord models when present. Every method is
    # defensive: if the schema isn't there yet, #available? returns false and
    # the monitor skips all checks (Requirements US-2.4, US-7.5).
    class SolidQueue < Source
      def available?
        return false unless defined?(::SolidQueue::Job)

        ::SolidQueue::Job.connection.data_source_exists?("solid_queue_failed_executions")
      rescue StandardError
        false
      end

      def failed_executions_since(since_id, limit:)
        ::SolidQueue::FailedExecution
          .where("id > ?", since_id)
          .order(:id)
          .limit(limit)
          .includes(:job)
          .map do |fe|
            job = fe.job
            FailedRecord.new(
              id: fe.id,
              job_class: job&.class_name || "Unknown",
              queue_name: job&.queue_name || "unknown",
              error_message: extract_message(fe),
              failed_at: fe.created_at
            )
          end
      end

      def max_failed_execution_id
        ::SolidQueue::FailedExecution.maximum(:id)
      end

      def failed_count_since(since_id)
        ::SolidQueue::FailedExecution.where("id > ?", since_id).count
      end

      def queue_stats
        # Use ActiveRecord calculations (not a raw MIN pluck) so created_at comes
        # back as a properly time-zone-cast Time, not a naive DB string. Parsing
        # the string ourselves would misread UTC timestamps as local time and
        # invent a timezone-sized latency (e.g. +9h in JST).
        depths = ::SolidQueue::ReadyExecution.group(:queue_name).count
        oldest = ::SolidQueue::ReadyExecution.group(:queue_name).minimum(:created_at)
        depths.map do |queue_name, depth|
          QueueStat.new(queue_name: queue_name, depth: depth.to_i, oldest_enqueued_at: oldest[queue_name])
        end
      end

      def stuck_claimed_executions(older_than:)
        cutoff = now - older_than
        ::SolidQueue::ClaimedExecution
          .where("created_at < ?", cutoff)
          .includes(:job)
          .map do |ce|
            job = ce.job
            ClaimedRecord.new(
              job_id: ce.job_id,
              job_class: job&.class_name || "Unknown",
              queue_name: job&.queue_name || "unknown",
              claimed_at: ce.created_at
            )
          end
      end

      def live_process_count(heartbeat_within:)
        cutoff = now - heartbeat_within
        ::SolidQueue::Process.where("last_heartbeat_at >= ?", cutoff).count
      end

      def total_process_count
        ::SolidQueue::Process.count
      end

      private

      def extract_message(failed_execution)
        # Solid Queue stores a serialized error; prefer its parsed accessors,
        # fall back to the first line of the raw error string.
        if failed_execution.respond_to?(:exception_class) && failed_execution.exception_class
          msg = failed_execution.respond_to?(:message) ? failed_execution.message : nil
          return "#{failed_execution.exception_class}: #{msg}".strip[0, 500]
        end

        failed_execution.error.to_s.lines.first.to_s.strip[0, 500]
      rescue StandardError
        "(error details unavailable)"
      end
    end
  end
end
