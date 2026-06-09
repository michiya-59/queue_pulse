# frozen_string_literal: true

require "timeout"

module QueuePulse
  # Runs one monitoring pass: evaluate enabled checks, collect alerts, deliver
  # to every notifier. Heavily isolated — a failing check or notifier is logged
  # and never propagates to the host app (Requirements US-6.1, US-6.5, US-7.4/5).
  class Monitor
    CHECK_CLASSES = {
      failures: Checks::Failures,
      queue_latency: Checks::QueueLatency,
      queue_depth: Checks::QueueDepth,
      stuck_jobs: Checks::StuckJobs,
      worker_liveness: Checks::WorkerLiveness
    }.freeze

    def initialize(config:, source: nil)
      @config = config
      @source = source || Source::SolidQueue.new
      @state = State.new(config.cache)
    end

    # @return [Array<QueuePulse::Alert>] delivered alerts
    def run
      unless @source.available?
        logger.warn("[QueuePulse] Solid Queue tables not found; skipping checks")
        return []
      end

      if @config.notifiers.empty?
        logger.warn("[QueuePulse] no notifiers configured; skipping checks")
        return []
      end

      alerts = Timeout.timeout(@config.check_timeout) { collect_alerts }
      deliver(alerts)
      alerts
    rescue Timeout::Error
      logger.error("[QueuePulse] check pass exceeded #{@config.check_timeout}s and was aborted")
      []
    end

    private

    def collect_alerts
      Configuration::ALL_CHECKS.each_with_object([]) do |name, alerts|
        next unless @config.check_enabled?(name)

        klass = CHECK_CLASSES.fetch(name)
        begin
          alerts.concat(klass.new(@config, @source, @state).call)
        rescue StandardError => e
          logger.error("[QueuePulse] check #{name} failed: #{e.class}: #{e.message}")
        end
      end
    end

    def deliver(alerts)
      return if alerts.empty?

      @config.notifiers.each do |notifier|
        notifier.deliver(alerts)
      rescue StandardError => e
        logger.error("[QueuePulse] notifier #{notifier.class} failed: #{e.class}: #{e.message}")
      end
    end

    def logger
      @config.logger
    end
  end
end
