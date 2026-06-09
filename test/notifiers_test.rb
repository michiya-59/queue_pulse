# frozen_string_literal: true

require "test_helper"

module QueuePulse
  class NotifiersTest < TestCase
    def sample_alert
      Alert.new(
        type: :job_failed, severity: :critical,
        title: "Job failed: ChargeJob", message: "ChargeJob failed: boom",
        fingerprint: "job_failed:1", context: { job_class: "ChargeJob", queue_name: "billing" }
      )
    end

    def test_slack_payload_shape
      payload = Notifiers::Slack.new(webhook_url: "https://hooks.slack.test/x").payload([sample_alert])
      assert payload.key?(:blocks)
      text = payload[:blocks].map { |b| b.dig(:text, :text) }.compact.join
      assert_includes text, "Job failed: ChargeJob"
      assert_includes text, "🔴"
    end

    def test_webhook_payload_shape
      payload = Notifiers::Webhook.new(url: "https://example.test/hook").payload([sample_alert])
      assert_equal "queue_pulse", payload[:source]
      assert_equal QueuePulse::VERSION, payload[:version]
      assert_equal :job_failed, payload[:alerts].first[:type]
    end

    def test_email_subject_and_body
      mailer = Notifiers::Email.new(to: "ops@example.com")
      assert_equal "[QueuePulse] Job failed: ChargeJob", mailer.subject([sample_alert])
      assert_equal "[QueuePulse] 2 alerts", mailer.subject([sample_alert, sample_alert])
      body = mailer.body([sample_alert])
      assert_includes body, "ChargeJob failed: boom"
      assert_includes body, "queue_name: billing"
    end

    # --- HTTP retry behaviour (US-6.6) --------------------------------------
    class ProbeNotifier < Notifiers::Base
      attr_reader :attempts
      attr_accessor :responder

      def initialize
        super
        @attempts = 0
      end

      def call_post
        post("https://example.test/x", body: "{}")
      end

      # no real sleeping in tests
      def retry_backoff(_attempt) = 0

      private

      def http_post(_uri, _body, _headers)
        @attempts += 1
        @responder.call
      end
    end

    def test_post_retries_then_raises_on_persistent_failure
      probe = ProbeNotifier.new
      server_error = Net::HTTPInternalServerError.new("1.1", "500", "Internal Server Error")
      probe.responder = -> { server_error } # non-2xx every time
      assert_raises(QueuePulse::Error) { probe.call_post }
      assert_equal 3, probe.attempts, "1 initial + 2 retries"
    end

    def test_post_succeeds_without_retry
      probe = ProbeNotifier.new
      ok = Net::HTTPOK.new("1.1", "200", "OK")
      probe.responder = -> { ok }
      assert_same ok, probe.call_post
      assert_equal 1, probe.attempts
    end

    def test_post_recovers_after_transient_failure
      probe = ProbeNotifier.new
      ok = Net::HTTPOK.new("1.1", "200", "OK")
      seq = [-> { raise Timeout::Error }, -> { ok }]
      probe.responder = -> { seq.shift.call }
      assert_same ok, probe.call_post
      assert_equal 2, probe.attempts
    end
  end
end
