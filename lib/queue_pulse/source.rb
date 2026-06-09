# frozen_string_literal: true

module QueuePulse
  # A Source abstracts every read of Solid Queue's tables. Production uses
  # Source::SolidQueue; tests use Source::Fake. Checks depend only on this
  # interface, so the core logic is verifiable without a real database.
  class Source
    # --- Value records returned to checks -------------------------------------
    FailedRecord = Struct.new(:id, :job_class, :queue_name, :error_message, :failed_at, keyword_init: true)
    QueueStat    = Struct.new(:queue_name, :depth, :oldest_enqueued_at, keyword_init: true)
    ClaimedRecord = Struct.new(:job_id, :job_class, :queue_name, :claimed_at, keyword_init: true)

    # Is the Solid Queue schema present and readable? When false, all checks
    # are skipped (the app may simply not have Solid Queue set up yet).
    def available?
      raise NotImplementedError
    end

    def now
      Time.now
    end

    # @return [Array<FailedRecord>] failed executions with id > since_id
    def failed_executions_since(_since_id, limit:)
      raise NotImplementedError
    end

    # @return [Integer, nil] the largest failed-execution id currently present
    def max_failed_execution_id
      raise NotImplementedError
    end

    # @return [Integer] number of failed executions with id > since_id
    def failed_count_since(_since_id)
      raise NotImplementedError
    end

    # @return [Array<QueueStat>] per-queue ready depth and oldest enqueue time
    def queue_stats
      raise NotImplementedError
    end

    # @return [Array<ClaimedRecord>] jobs claimed before (now - older_than secs)
    def stuck_claimed_executions(older_than:)
      raise NotImplementedError
    end

    # Number of processes whose heartbeat is within `heartbeat_within` seconds.
    def live_process_count(heartbeat_within:)
      raise NotImplementedError
    end

    # Total processes ever registered (used to distinguish "never started" from
    # "all died").
    def total_process_count
      raise NotImplementedError
    end

    # In-memory implementation for tests and local experiments.
    class Fake < Source
      attr_accessor :available, :clock

      def initialize(now: Time.now)
        super()
        @available = true
        @clock = now
        @failed = []
        @queue_stats = []
        @claimed = []
        @processes = [] # array of heartbeat Times
      end

      def available? = @available
      def now = @clock

      # --- test setters --------------------------------------------------------
      def add_failed(id:, job_class:, queue_name:, error_message:, failed_at: @clock)
        @failed << FailedRecord.new(id: id, job_class: job_class, queue_name: queue_name,
                                    error_message: error_message, failed_at: failed_at)
      end

      def set_queue(queue_name, depth:, oldest_enqueued_at: nil)
        @queue_stats.reject! { |q| q.queue_name == queue_name }
        @queue_stats << QueueStat.new(queue_name: queue_name, depth: depth, oldest_enqueued_at: oldest_enqueued_at)
      end

      def add_claimed(job_id:, job_class:, queue_name:, claimed_at:)
        @claimed << ClaimedRecord.new(job_id: job_id, job_class: job_class, queue_name: queue_name, claimed_at: claimed_at)
      end

      def add_process(last_heartbeat_at:)
        @processes << last_heartbeat_at
      end

      # --- Source interface ----------------------------------------------------
      def failed_executions_since(since_id, limit:)
        @failed.select { |f| f.id > since_id }.sort_by(&:id).first(limit)
      end

      def max_failed_execution_id
        @failed.map(&:id).max
      end

      def failed_count_since(since_id)
        @failed.count { |f| f.id > since_id }
      end

      def queue_stats
        @queue_stats
      end

      def stuck_claimed_executions(older_than:)
        cutoff = @clock - older_than
        @claimed.select { |c| c.claimed_at < cutoff }
      end

      def live_process_count(heartbeat_within:)
        cutoff = @clock - heartbeat_within
        @processes.count { |hb| hb >= cutoff }
      end

      def total_process_count
        @processes.size
      end
    end
  end
end
