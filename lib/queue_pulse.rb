# frozen_string_literal: true

require "logger"

require_relative "queue_pulse/version"
require_relative "queue_pulse/memory_store"
require_relative "queue_pulse/configuration"
require_relative "queue_pulse/alert"
require_relative "queue_pulse/state"
require_relative "queue_pulse/source"
require_relative "queue_pulse/source/solid_queue"
require_relative "queue_pulse/checks/base"
require_relative "queue_pulse/checks/failures"
require_relative "queue_pulse/checks/queue_latency"
require_relative "queue_pulse/checks/queue_depth"
require_relative "queue_pulse/checks/stuck_jobs"
require_relative "queue_pulse/checks/worker_liveness"
require_relative "queue_pulse/notifiers/base"
require_relative "queue_pulse/notifiers/test"
require_relative "queue_pulse/notifiers/slack"
require_relative "queue_pulse/notifiers/webhook"
require_relative "queue_pulse/notifiers/email"
require_relative "queue_pulse/monitor"
require_relative "queue_pulse/poller"

# QueuePulse — immediate alerting + metrics for Solid Queue.
#
# Reads Solid Queue's existing tables (read-only, no migration) and notifies you
# the moment background jobs fail, stall, back up, or workers die.
module QueuePulse
  class Error < StandardError; end

  class << self
    # Configure QueuePulse, typically from config/initializers/queue_pulse.rb
    #
    #   QueuePulse.configure do |config|
    #     config.add_notifier QueuePulse::Notifiers::Slack.new(webhook_url: ENV["SLACK_WEBHOOK_URL"])
    #     config.queue_latency_threshold = 120
    #   end
    def configure
      yield config if block_given?
      config
    end

    def config
      @config ||= Configuration.new
    end

    def reset_config!
      @config = Configuration.new
    end

    def logger
      config.logger
    end

    # Run one full monitoring pass and deliver any alerts.
    # Fully exception-isolated: never raises into the host app.
    #
    # @param source [QueuePulse::Source] optional override (used in tests)
    # @return [Array<QueuePulse::Alert>] the alerts that were delivered
    def check!(source: nil)
      return [] unless config.enabled

      Monitor.new(config: config, source: source).run
    rescue StandardError => e
      logger.error("[QueuePulse] check! failed: #{e.class}: #{e.message}")
      []
    end
  end
end

require_relative "queue_pulse/check_job" if defined?(ActiveJob::Base)
require_relative "queue_pulse/railtie" if defined?(Rails::Railtie)
