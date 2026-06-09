# frozen_string_literal: true

module QueuePulse
  # Holds all tunable settings. Sensible defaults mean a user only has to add a
  # notifier to get value. See docs/requirements.md (US-1, US-3).
  class Configuration
    # All checks shipped in Phase 1, in evaluation order.
    ALL_CHECKS = %i[failures queue_latency queue_depth stuck_jobs worker_liveness].freeze

    attr_accessor :enabled,
                  :poll_interval,
                  :queue_latency_threshold,
                  :queue_depth_threshold,
                  :stuck_job_threshold,
                  :worker_heartbeat_threshold,
                  :alert_cooldown,
                  :failure_burst_threshold,
                  :check_timeout,
                  :notifiers,
                  :enabled_checks,
                  :environment_label,
                  :include_arguments,
                  :logger

    attr_writer :cache

    def initialize
      @enabled = true
      @poll_interval = 30                 # seconds (Railtie poller)
      @queue_latency_threshold = 300      # seconds a job may wait before alerting
      @queue_depth_threshold = 1_000      # ready jobs per queue before alerting
      @stuck_job_threshold = 600          # seconds a claimed job may run before alerting
      @worker_heartbeat_threshold = 120   # seconds before a process is "dead"
      @alert_cooldown = 900               # seconds to suppress duplicate state alerts
      @failure_burst_threshold = 25       # collapse into a summary above this many
      @check_timeout = 25                 # seconds; abort a slow pass
      @notifiers = []
      @enabled_checks = ALL_CHECKS.dup
      @environment_label = default_environment
      @include_arguments = false          # never send raw job arguments by default
      @logger = default_logger
      @cache = nil
    end

    def add_notifier(notifier)
      @notifiers << notifier
      notifier
    end

    def check_enabled?(name)
      @enabled_checks.include?(name)
    end

    # Cache store for dedupe/cooldown state. Prefers Rails.cache, falls back to
    # an in-process MemoryStore so the gem works even without a configured cache.
    def cache
      @cache ||= rails_cache || MemoryStore.new
    end

    private

    def rails_cache
      return nil unless defined?(Rails)

      store = Rails.respond_to?(:cache) ? Rails.cache : nil
      # A NullStore would silently drop our dedupe state → prefer MemoryStore.
      return nil if store.nil? || store.class.name.to_s.include?("NullStore")

      store
    end

    def default_environment
      return ENV["RAILS_ENV"] if ENV["RAILS_ENV"]
      return Rails.env.to_s if defined?(Rails) && Rails.respond_to?(:env)

      ENV["RACK_ENV"] || "development"
    end

    def default_logger
      if defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger
        Rails.logger
      else
        Logger.new($stdout).tap { |l| l.level = Logger::INFO }
      end
    end
  end
end
