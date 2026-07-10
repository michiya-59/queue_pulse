# QueuePulse

**Know the moment your Solid Queue jobs break — without running Datadog.**

[Solid Queue](https://github.com/rails/solid_queue) is the default Active Job backend in Rails 8.
Its dashboard, [Mission Control Jobs](https://github.com/rails/mission_control-jobs), is great for
*looking* at jobs — but it has **no alerting** and **no historical metrics**. So today you either
find out your jobs are failing when a customer emails you, or you bolt on a heavyweight APM
(Datadog/New Relic) that's overkill for a small app.

QueuePulse fills that gap. It reads Solid Queue's existing tables (read-only, **no migration, no extra
service**) and pings you the moment something goes wrong:

- 🔴 **Job failures** — alerted the instant a job lands in `failed_executions`
- 🟠 **Queue latency** — oldest job has been waiting too long (work is backing up)
- 🟠 **Queue depth** — a queue is piling up beyond your threshold
- 🟠 **Stuck jobs** — a job has been running far longer than it should
- 🔴 **Dead workers** — no worker/dispatcher heartbeat = nothing is processing jobs

Delivered to **Slack, email, or any webhook**.

> Status: early. The free gem (this repo) is the open-source core. A hosted dashboard with
> historical metrics and AI failure summaries is on the roadmap —
> **[join the waitlist »](https://queue-pulse.vercel.app)**.

## Install

```ruby
# Gemfile
gem "queue_pulse"
```

```bash
bundle install
```

## Configure

```ruby
# config/initializers/queue_pulse.rb
QueuePulse.configure do |config|
  config.add_notifier QueuePulse::Notifiers::Slack.new(webhook_url: ENV["SLACK_WEBHOOK_URL"])

  # Optional — every setting has a sensible default:
  config.queue_latency_threshold = 300   # seconds a job may wait before alerting
  config.queue_depth_threshold   = 1_000 # ready jobs per queue before alerting
  config.stuck_job_threshold     = 600   # seconds a running job may take before alerting
  config.alert_cooldown          = 900   # seconds before re-alerting the same condition
  config.environment_label       = Rails.env
end
```

### Run the checks

Schedule it with Solid Queue's own recurring tasks (recommended):

```yaml
# config/recurring.yml
queue_pulse_check:
  class: QueuePulse::CheckJob
  schedule: every minute
```

Or run on demand:

```bash
bin/rails queue_pulse:check
```

Or run an in-process poller (opt-in):

```ruby
QueuePulse.start_poller!  # checks every config.poll_interval seconds
```

## Notifiers

```ruby
QueuePulse::Notifiers::Slack.new(webhook_url: "https://hooks.slack.com/...")
QueuePulse::Notifiers::Webhook.new(url: "https://example.com/hook", headers: { "Authorization" => "Bearer ..." })
QueuePulse::Notifiers::Email.new(to: "ops@example.com")
```

Add your own by subclassing `QueuePulse::Notifiers::Base` and implementing `#deliver(alerts)`.

## Design principles

- **No migration, no extra service.** Reads Solid Queue tables directly; dedupe state lives in `Rails.cache`.
- **Safe by default.** Read-only queries, every check and notifier is exception-isolated — QueuePulse can never take down your app. Raw job arguments are never sent unless you opt in.
- **Quiet.** Cooldowns and burst-collapsing mean you get signal, not spam.

## Requirements

Ruby ≥ 3.1, Rails ≥ 7.1, solid_queue ≥ 1.0.

## Development

```bash
bundle install
rake test
```

## License

MIT — see [LICENSE.txt](LICENSE.txt).
