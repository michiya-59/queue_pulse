# frozen_string_literal: true

require "test_helper"

module QueuePulse
  class MonitorTest < TestCase
    class RaisingNotifier < Notifiers::Base
      def deliver(_alerts)
        raise "notifier exploded"
      end
    end

    def test_skips_when_source_unavailable
      source = build_source
      source.available = false
      QueuePulse.config.add_notifier(Notifiers::Test.new)
      assert_empty Monitor.new(config: QueuePulse.config, source: source).run
    end

    def test_skips_when_no_notifiers
      source = build_source
      @state.set_failed_high_water_mark(0)
      source.add_failed(id: 1, job_class: "J", queue_name: "q", error_message: "e")
      assert_empty Monitor.new(config: QueuePulse.config, source: source).run
    end

    def test_delivers_alerts_to_notifier
      source = build_source
      @state.set_failed_high_water_mark(0)
      source.add_failed(id: 1, job_class: "ChargeJob", queue_name: "billing", error_message: "boom")
      notifier = Notifiers::Test.new
      QueuePulse.config.add_notifier(notifier)

      alerts = Monitor.new(config: QueuePulse.config, source: source).run
      assert_equal 1, alerts.size
      assert_equal 1, notifier.delivered.size
      assert_equal :job_failed, notifier.delivered.first.type
    end

    def test_one_failing_notifier_does_not_block_others
      source = build_source
      @state.set_failed_high_water_mark(0)
      source.add_failed(id: 1, job_class: "J", queue_name: "q", error_message: "e")
      good = Notifiers::Test.new
      QueuePulse.config.add_notifier(RaisingNotifier.new)
      QueuePulse.config.add_notifier(good)

      alerts = Monitor.new(config: QueuePulse.config, source: source).run
      assert_equal 1, alerts.size
      assert_equal 1, good.delivered.size, "good notifier still receives despite the other raising"
    end

    def test_check_exception_is_isolated
      source = build_source
      def source.queue_stats
        raise "db blew up"
      end
      @state.set_failed_high_water_mark(0)
      source.add_failed(id: 1, job_class: "J", queue_name: "q", error_message: "e")
      notifier = Notifiers::Test.new
      QueuePulse.config.add_notifier(notifier)

      # queue_latency/queue_depth will raise, but failures must still deliver
      alerts = Monitor.new(config: QueuePulse.config, source: source).run
      assert_equal 1, notifier.delivered.size
      assert_equal :job_failed, alerts.first.type
    end

    def test_check_top_level_never_raises
      # QueuePulse.check! must swallow everything
      QueuePulse.config.add_notifier(Notifiers::Test.new)
      broken = build_source
      def broken.available?
        raise "kaboom"
      end
      assert_equal [], QueuePulse.check!(source: broken)
    end

    def test_disabled_check_is_skipped
      source = build_source
      @state.set_failed_high_water_mark(0)
      source.add_failed(id: 1, job_class: "J", queue_name: "q", error_message: "e")
      QueuePulse.config.enabled_checks = %i[queue_latency] # failures disabled
      QueuePulse.config.add_notifier(Notifiers::Test.new)
      assert_empty Monitor.new(config: QueuePulse.config, source: source).run
    end
  end
end
