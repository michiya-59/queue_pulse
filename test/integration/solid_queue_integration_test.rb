# frozen_string_literal: true

# Integration test against the REAL Solid Queue schema.
#
# We load Solid Queue's actual queue_schema.rb into an in-memory SQLite DB
# (so the table/column structure is genuinely Solid Queue's, not a mock) and
# define thin ActiveRecord models on the SolidQueue namespace that mirror the
# gem's behaviour (serialize :error as JSON, exception_class/message, belongs_to
# :job). QueuePulse::Source::SolidQueue then runs against those real tables —
# catching any column/SQL mistakes that the Fake-based unit tests can't.
#
# Skips automatically if active_record / sqlite3 / solid_queue aren't installed,
# so the pure-unit suite still runs in a bare environment.

require "test_helper"

INTEGRATION_READY =
  begin
    require "active_record"
    require "active_support/all"
    require "sqlite3"
    SOLID_QUEUE_SCHEMA =
      File.join(
        Gem::Specification.find_by_name("solid_queue").gem_dir,
        "lib/generators/solid_queue/install/templates/db/queue_schema.rb"
      )
    File.exist?(SOLID_QUEUE_SCHEMA)
  rescue LoadError, Gem::MissingSpecError
    false
  end

if INTEGRATION_READY
  # --- Thin models mapping the real Solid Queue tables ----------------------
  module SolidQueue
    class Record < ActiveRecord::Base
      self.abstract_class = true
    end

    class Job < Record
      self.table_name = "solid_queue_jobs"
    end

    class Execution < Record
      self.abstract_class = true
    end

    class FailedExecution < Execution
      self.table_name = "solid_queue_failed_executions"
      belongs_to :job, class_name: "SolidQueue::Job"
      serialize :error, coder: JSON

      %i[exception_class message backtrace].each do |attr|
        define_method(attr) { error.with_indifferent_access[attr] }
      end
    end

    class ReadyExecution < Execution
      self.table_name = "solid_queue_ready_executions"
      belongs_to :job, class_name: "SolidQueue::Job"
    end

    class ClaimedExecution < Execution
      self.table_name = "solid_queue_claimed_executions"
      belongs_to :job, class_name: "SolidQueue::Job"
    end

    class Process < Record
      self.table_name = "solid_queue_processes"
    end
  end
end

module QueuePulse
  class SolidQueueIntegrationTest < TestCase
    def setup
      super
      skip "active_record/sqlite3/solid_queue not available" unless INTEGRATION_READY

      ActiveRecord::Migration.verbose = false
      ActiveRecord::Base.logger = nil
      ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
      load SOLID_QUEUE_SCHEMA

      @now = Time.now
      @source = QueuePulse::Source::SolidQueue.new
      QueuePulse::State.new(@store).set_failed_high_water_mark(0)
    end

    def make_job(class_name:, queue_name:)
      SolidQueue::Job.create!(class_name: class_name, queue_name: queue_name,
                              created_at: @now, updated_at: @now)
    end

    def test_adapter_is_available_against_real_schema
      assert @source.available?, "adapter should detect the real solid_queue tables"
    end

    def test_detects_real_failed_execution_with_json_error
      job = make_job(class_name: "ChargeCustomerJob", queue_name: "billing")
      SolidQueue::FailedExecution.create!(
        job: job, created_at: @now,
        error: { "exception_class" => "Stripe::APIError", "message" => "gateway timeout", "backtrace" => [] }
      )

      alerts = Checks::Failures.new(QueuePulse.config, @source, @state).call
      assert_equal 1, alerts.size
      alert = alerts.first
      assert_equal :job_failed, alert.type
      assert_includes alert.message, "ChargeCustomerJob"
      assert_includes alert.message, "Stripe::APIError"
      assert_includes alert.message, "gateway timeout"
      assert_equal "billing", alert.context[:queue_name]
    end

    def test_detects_queue_latency_and_depth_from_real_tables
      job = make_job(class_name: "MailerJob", queue_name: "mailers")
      SolidQueue::ReadyExecution.create!(job: job, queue_name: "mailers",
                                         priority: 0, created_at: @now - 700)

      QueuePulse.config.queue_latency_threshold = 300
      latency = Checks::QueueLatency.new(QueuePulse.config, @source, @state).call
      assert_equal 1, latency.size
      assert_equal "mailers", latency.first.context[:queue_name]
      seconds = latency.first.context[:latency_seconds]
      # Tight bound: ~700s. A timezone misread would show ±32400s, so this also
      # guards against the UTC-vs-local bug.
      assert_operator seconds, :>=, 600
      assert_operator seconds, :<, 900
    end

    def test_fresh_ready_execution_does_not_falsely_alert
      job = make_job(class_name: "FreshJob", queue_name: "default")
      SolidQueue::ReadyExecution.create!(job: job, queue_name: "default", priority: 0, created_at: @now)
      QueuePulse.config.queue_latency_threshold = 300
      assert_empty Checks::QueueLatency.new(QueuePulse.config, @source, @state).call,
                   "a just-enqueued job must not trigger latency (guards against timezone skew)"
    end

    def test_detects_stuck_job_from_real_tables
      job = make_job(class_name: "ReportJob", queue_name: "reports")
      SolidQueue::ClaimedExecution.create!(job: job, created_at: @now - 1200)

      QueuePulse.config.stuck_job_threshold = 600
      alerts = Checks::StuckJobs.new(QueuePulse.config, @source, @state).call
      assert_equal 1, alerts.size
      assert_equal "ReportJob", alerts.first.context[:job_class]
    end

    def test_detects_dead_workers_from_real_tables
      SolidQueue::Process.create!(kind: "Worker", pid: 123, name: "worker-1",
                                  last_heartbeat_at: @now - 600, created_at: @now - 3600)
      alerts = Checks::WorkerLiveness.new(QueuePulse.config, @source, @state).call
      assert_equal 1, alerts.size
      assert_equal :workers_down, alerts.first.type
    end

    def test_full_check_end_to_end_against_real_tables
      job = make_job(class_name: "ChargeJob", queue_name: "billing")
      SolidQueue::FailedExecution.create!(job: job, created_at: @now,
                                          error: { "exception_class" => "RuntimeError", "message" => "boom" })
      notifier = Notifiers::Test.new
      QueuePulse.config.add_notifier(notifier)

      alerts = QueuePulse.check!(source: @source)
      assert_includes alerts.map(&:type), :job_failed
      assert_equal alerts.size, notifier.delivered.size
    end
  end
end
