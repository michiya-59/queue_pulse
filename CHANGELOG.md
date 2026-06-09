# Changelog

All notable changes to this project are documented here.
This project adheres to [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-06-09
Initial open-source release (Phase 1 — the free core).

### Added
- Read-only monitoring of Solid Queue with **no migration and no extra service**.
- Five checks: job failures (with burst-collapsing), queue latency, queue depth,
  stuck (long-running) jobs, and worker-liveness (dead-worker) detection.
- Notifiers: Slack, generic Webhook, Email (ActionMailer), plus a Test notifier.
- Alert deduplication via a failed-execution high-water mark and per-condition cooldowns,
  backed by `Rails.cache` (with an in-process fallback).
- Execution via `QueuePulse.check!`, `QueuePulse::CheckJob` (for Solid Queue recurring tasks),
  a `queue_pulse:check` rake task, and an opt-in in-process poller.
- Full exception isolation: a failing check or notifier never propagates to the host app.
