# frozen_string_literal: true

require "test_helper"

module QueuePulse
  class ChecksTest < TestCase
    # ---- Failures (US-2) ----------------------------------------------------
    def test_failures_establishes_silent_baseline_on_first_run
      source = build_source
      source.add_failed(id: 5, job_class: "OldJob", queue_name: "default", error_message: "boom")
      alerts = Checks::Failures.new(QueuePulse.config, source, @state).call
      assert_empty alerts, "must not replay history on first run"
      assert_equal 5, @state.failed_high_water_mark
    end

    def test_failures_alerts_on_new_failure
      source = build_source
      @state.set_failed_high_water_mark(0)
      source.add_failed(id: 1, job_class: "ChargeJob", queue_name: "billing", error_message: "Stripe timeout")

      alerts = Checks::Failures.new(QueuePulse.config, source, @state).call
      assert_equal 1, alerts.size
      alert = alerts.first
      assert_equal :job_failed, alert.type
      assert_equal :critical, alert.severity
      assert_includes alert.message, "ChargeJob"
      assert_includes alert.message, "Stripe timeout"
      assert_equal 1, @state.failed_high_water_mark
    end

    def test_failures_does_not_realert_same_id
      source = build_source
      @state.set_failed_high_water_mark(0)
      source.add_failed(id: 1, job_class: "J", queue_name: "default", error_message: "e")
      Checks::Failures.new(QueuePulse.config, source, @state).call
      again = Checks::Failures.new(QueuePulse.config, source, @state).call
      assert_empty again
    end

    def test_failures_collapses_burst_into_summary
      source = build_source
      QueuePulse.config.failure_burst_threshold = 2
      @state.set_failed_high_water_mark(0)
      (1..5).each { |i| source.add_failed(id: i, job_class: "J#{i}", queue_name: "default", error_message: "e") }

      alerts = Checks::Failures.new(QueuePulse.config, source, @state).call
      assert_equal 1, alerts.size
      assert_equal :job_failure_burst, alerts.first.type
      assert_equal 5, alerts.first.context[:count]
      assert_equal 5, @state.failed_high_water_mark
    end

    # ---- Queue latency (US-3.1) --------------------------------------------
    def test_queue_latency_alerts_over_threshold
      source = build_source
      QueuePulse.config.queue_latency_threshold = 300
      source.set_queue("default", depth: 10, oldest_enqueued_at: source.now - 600)

      alerts = Checks::QueueLatency.new(QueuePulse.config, source, @state).call
      assert_equal 1, alerts.size
      assert_equal :queue_latency, alerts.first.type
      assert_equal 600, alerts.first.context[:latency_seconds]
    end

    def test_queue_latency_ignores_fresh_queue
      source = build_source
      source.set_queue("default", depth: 10, oldest_enqueued_at: source.now - 10)
      assert_empty Checks::QueueLatency.new(QueuePulse.config, source, @state).call
    end

    def test_queue_latency_cooldown_suppresses_second_alert
      source = build_source
      source.set_queue("default", depth: 10, oldest_enqueued_at: source.now - 600)
      first = Checks::QueueLatency.new(QueuePulse.config, source, @state).call
      second = Checks::QueueLatency.new(QueuePulse.config, source, @state).call
      assert_equal 1, first.size
      assert_empty second, "cooldown must suppress repeat alert"
    end

    # ---- Queue depth (US-3.2) ----------------------------------------------
    def test_queue_depth_alerts_over_threshold
      source = build_source
      QueuePulse.config.queue_depth_threshold = 100
      source.set_queue("mailers", depth: 250, oldest_enqueued_at: source.now)
      alerts = Checks::QueueDepth.new(QueuePulse.config, source, @state).call
      assert_equal 1, alerts.size
      assert_equal 250, alerts.first.context[:depth]
    end

    # ---- Stuck jobs (US-4) --------------------------------------------------
    def test_stuck_job_alerts
      source = build_source
      QueuePulse.config.stuck_job_threshold = 600
      source.add_claimed(job_id: 99, job_class: "ReportJob", queue_name: "default", claimed_at: source.now - 900)
      alerts = Checks::StuckJobs.new(QueuePulse.config, source, @state).call
      assert_equal 1, alerts.size
      assert_equal :stuck_job, alerts.first.type
      assert_equal 900, alerts.first.context[:running_seconds]
    end

    def test_stuck_job_ignores_fast_job
      source = build_source
      source.add_claimed(job_id: 1, job_class: "F", queue_name: "default", claimed_at: source.now - 5)
      assert_empty Checks::StuckJobs.new(QueuePulse.config, source, @state).call
    end

    # ---- Worker liveness (US-5) --------------------------------------------
    def test_workers_down_when_all_heartbeats_stale
      source = build_source
      source.add_process(last_heartbeat_at: source.now - 600) # stale
      alerts = Checks::WorkerLiveness.new(QueuePulse.config, source, @state).call
      assert_equal 1, alerts.size
      assert_equal :workers_down, alerts.first.type
      assert_equal :critical, alerts.first.severity
    end

    def test_no_alert_when_a_worker_is_alive
      source = build_source
      source.add_process(last_heartbeat_at: source.now - 5)
      assert_empty Checks::WorkerLiveness.new(QueuePulse.config, source, @state).call
    end

    def test_no_alert_when_no_processes_ever_registered
      source = build_source # zero processes
      assert_empty Checks::WorkerLiveness.new(QueuePulse.config, source, @state).call
    end
  end
end
