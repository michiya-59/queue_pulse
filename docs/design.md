# QueuePulse — Design

## Overview
Solid Queue の既存テーブルを**読み取り専用**でポーリングし、5種のチェック(失敗/キュー遅延/キュー滞積/スタック/ワーカー死活)を評価、
アラートを生成して各 notifier へ配信する Rails gem。マイグレーション不要・別サービス不要が設計上の制約。

## Architecture
```
                ┌─────────────────────────────────────────────┐
  schedule ───► │ QueuePulse.check! / CheckJob / rake task     │
 (recurring)    └───────────────────┬─────────────────────────┘
                                    ▼
                          ┌───────────────────┐     reads (RO)   ┌───────────────┐
                          │ QueuePulse::Monitor│◄────────────────│ Source        │
                          └─────────┬─────────┘                  │ (SolidQueue / │
                          runs each │                            │  Fake for test)│
                                    ▼                            └───────────────┘
                  ┌──────────────────────────────┐
                  │ Checks::Failures             │   uses ┌──────────────┐
                  │ Checks::QueueLatency         │◄──────►│ State        │
                  │ Checks::QueueDepth           │ dedupe │ (Rails.cache)│
                  │ Checks::StuckJobs            │        └──────────────┘
                  │ Checks::WorkerLiveness       │
                  └───────────────┬──────────────┘
                                  ▼ [Alert]
                  ┌──────────────────────────────┐
                  │ Notifiers (Slack/Webhook/Mail)│ ──► Slack / HTTP / Email
                  └──────────────────────────────┘
```

## Components and Interfaces

### `QueuePulse` (entrypoint)
- `.configure { |config| ... }` / `.config` / `.reset_config!`
- `.check!` → `Monitor.new(config).run` を例外隔離で実行
- `.logger`

### `QueuePulse::Configuration`
属性(既定値):
`enabled(true)`, `poll_interval(30)`, `queue_latency_threshold(300)`, `queue_depth_threshold(1000)`,
`stuck_job_threshold(600)`, `worker_heartbeat_threshold(120)`, `alert_cooldown(900)`,
`failure_burst_threshold(25)`, `check_timeout(25)`, `notifiers([])`, `cache(Rails.cache or MemoryStore)`,
`logger`, `environment_label`, `include_arguments(false)`。
- `add_notifier(notifier)` ヘルパ。`enabled_checks`(既定全部、無効化可)。

### `QueuePulse::Source` (抽象)
Solid Queue 依存をここに閉じ込め、テストで差し替え可能にする。メソッド:
- `available?` → テーブルが存在するか
- `now` → 現在時刻(テストで固定可能)
- `failed_executions_since(id, limit:)` → `[FailedRecord(id, job_class, queue_name, error_message, failed_at)]`
- `max_failed_execution_id`
- `queue_stats` → `[QueueStat(queue_name, depth, oldest_enqueued_at)]`
- `stuck_claimed_executions(older_than:)` → `[ClaimedRecord(job_id, job_class, queue_name, claimed_at)]`
- `live_process_count(heartbeat_within:)` / `total_process_count`

実装: `Source::SolidQueue`(本番), `Source::Fake`(テスト)。

### `QueuePulse::Checks::Base`
- `initialize(config, source, state)` / `#call → [Alert]`
- 各チェックは純粋にデータ→Alert配列を返す。副作用(通知)は持たない。

### `QueuePulse::Alert` (値オブジェクト)
`type`(symbol), `severity`(:info/:warning/:critical), `title`, `message`,
`context`(Hash), `fingerprint`(dedupe/cooldown 用キー)。

### `QueuePulse::State`
`Rails.cache` を用いた小さなKVラッパ。
- `failed_high_water_mark` / `set_failed_high_water_mark(id)`
- `alerted_recently?(fingerprint)` / `mark_alerted(fingerprint, ttl)`
- cache が nil の場合は内蔵 MemoryStore にフォールバック。

### `QueuePulse::Monitor`
- `run`: source.available? を確認 → 有効チェックを順に実行 → Alert を集約 → cooldown 適用 → notifier へ配信。
- `check_timeout` を `Timeout.timeout` でガード。全体を rescue し `logger.error`。

### `QueuePulse::Notifiers::Base`
- `deliver(alerts)` を実装。HTTP 系は `Net::HTTP` + リトライ(最大2回)+ タイムアウト。
- `Slack`(webhook_url), `Webhook`(url, headers), `Email`(to, from, via ActionMailer), `Test`(配列に貯める/テスト用)。

### 実行系
- `QueuePulse::CheckJob < ActiveJob::Base`(queue は専用 `:queue_pulse`)→ `QueuePulse.check!`
- `lib/tasks/queue_pulse.rake` → `queue_pulse:check`
- `QueuePulse::Railtie` → initializer ロード、rake ロード、(任意)`config.queue_pulse.poller = true` で起動時にバックグラウンドスレッドで `poll_interval` 毎に check!

## Data Models（Solid Queue 読み取りマッピング）
| 信号 | 読むテーブル | 主なカラム |
|---|---|---|
| 失敗 | solid_queue_failed_executions (+ jobs) | id, job_id, error, created_at / class_name, queue_name |
| キュー遅延/滞積 | solid_queue_ready_executions | queue_name, created_at, count |
| スタック | solid_queue_claimed_executions (+ jobs) | created_at(claim時刻), job_id / class_name |
| ワーカー死活 | solid_queue_processes | kind, last_heartbeat_at |

## Error Handling
- Source 不在/テーブル無し → `available? == false` → 警告ログ + 全チェックskip(US-2.4, US-7.5)
- notifier 例外 → 捕捉・ログ・他継続(US-6.5)
- HTTP 失敗 → 最大2回リトライ → ログ(US-6.6)
- Monitor 全体 → rescue StandardError → ログ(アプリに伝播させない, 非機能1)

## Testing Strategy
- **単体(中心)**: `Source::Fake` を注入し、各 Check が正しい Alert を返すか。State の dedupe/cooldown。`Test` notifier で配信内容を検証。
- Configuration の既定値/上書き。
- Notifier の HTTP 整形(`Net::HTTP` をスタブ)。
- 実 Solid Queue 結合は手動/将来のCI(dummy Rails app)に委ねる。MVPはロジックの単体網羅を優先。

## 主要な設計判断
### Decision: ポーリング方式 vs Active Job コールバック
- **Context:** 失敗は callback で即捕捉できるが、滞積/スタック/ワーカー死活は callback では検知不能。
- **Decision:** DBポーリングを主軸にする(差別化点=「DBの真実を読む」)。
- **Rationale:** 5種の信号を単一機構で扱え、バックエンドの内部実装変化に強い。即時性は短い poll_interval(既定30s)で担保。

### Decision: マイグレーション無し(状態は Rails.cache)
- **Context:** 重複通知の抑制には状態が要るが、ユーザーDBにテーブルを足すと導入摩擦になる。
- **Decision:** dedupe/cooldown 状態は `Rails.cache` に置く。
- **Rationale:** 「マイグレーション不要」を死守(導入障壁の最小化=採用率)。cache 揮発時も再通知が増えるだけで安全側。
