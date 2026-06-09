# frozen_string_literal: true

require "test_helper"

module QueuePulse
  class ConfigurationTest < TestCase
    def test_sensible_defaults
      config = Configuration.new
      assert config.enabled
      assert_equal 300, config.queue_latency_threshold
      assert_equal 1_000, config.queue_depth_threshold
      assert_equal 600, config.stuck_job_threshold
      assert_equal 120, config.worker_heartbeat_threshold
      assert_equal 900, config.alert_cooldown
      assert_equal 25, config.failure_burst_threshold
      refute config.include_arguments, "must not include raw arguments by default"
      assert_equal Configuration::ALL_CHECKS, config.enabled_checks
    end

    def test_configure_yields_config_and_persists
      QueuePulse.configure do |c|
        c.queue_latency_threshold = 60
        c.add_notifier(Notifiers::Test.new)
      end
      assert_equal 60, QueuePulse.config.queue_latency_threshold
      assert_equal 1, QueuePulse.config.notifiers.size
    end

    def test_falls_back_to_memory_store_when_no_rails
      assert_instance_of MemoryStore, Configuration.new.cache
    end

    def test_check_enabled
      config = Configuration.new
      config.enabled_checks = %i[failures]
      assert config.check_enabled?(:failures)
      refute config.check_enabled?(:queue_depth)
    end
  end
end
