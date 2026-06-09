# QueuePulse — Requirements (EARS)

> Solid Queue 専用のジョブ監視・即時アラート + 履歴メトリクス。
> 本ドキュメントはフェーズ1(無料OSS gem)を実装可能なレベルまで具体化する。
> フェーズ2(ホスト型/課金)は概要のみ。

## ターゲットユーザー
Solid Queue(Rails 8標準)を本番運用する小〜中規模Railsチーム/個人開発者。
Datadog/New Relic等のAPMは過剰・高額だが、ジョブ障害には即気づきたい層。

---

## フェーズ1 MVP(無料OSS gem)

### US-1: 導入(設定)
**User Story:** Rails開発者として、gemを入れてinitializerに数行書くだけで監視を始めたい。別サービスやマイグレーション無しで。

**受け入れ条件:**
1. WHEN 開発者が gem を Gemfile に追加し `bundle install` する THEN system SHALL 追加のDBマイグレーション無しで動作する(Solid Queue の既存テーブルを読むのみ)
2. WHEN 開発者が `config/initializers/queue_pulse.rb` で `QueuePulse.configure` を呼ぶ THEN system SHALL 設定(通知先・閾値・有効化)を受け付ける
3. IF `QueuePulse.config.enabled` が false THEN system SHALL いかなるチェック・通知も行わない
4. WHEN 通知先(notifier)が1つも設定されていない THEN system SHALL 起動時に警告ログを出し、チェックはスキップする
5. WHEN 開発者が閾値を指定しない THEN system SHALL 安全なデフォルト値を用いる

### US-2: 失敗ジョブの即時検知
**User Story:** ジョブが失敗したら、ログを掘らずにすぐ知りたい。

**受け入れ条件:**
1. WHEN チェック実行時に前回チェック以降の新しい失敗実行(`solid_queue_failed_executions`)が存在する THEN system SHALL その各失敗について「ジョブクラス名・キュー名・例外メッセージ・発生時刻」を含むアラートを生成する
2. WHEN 同一の失敗実行(同一id)を既に通知済み THEN system SHALL 重複通知しない(高水位idで管理)
3. WHEN 1回のチェックで N(>閾値、既定25)件超の新規失敗が出る THEN system SHALL 個別通知せず「N件の失敗が発生」と集約した1通知にする(通知洪水の防止)
4. IF Solid Queue のテーブルがまだ存在しない(未セットアップ) THEN system SHALL クラッシュせず、警告ログを出して当該チェックをスキップする

### US-3: キュー滞留(遅延・滞積)の検知
**User Story:** ジョブが詰まって処理が遅れているのを、ユーザー影響が出る前に知りたい。

**受け入れ条件:**
1. WHEN あるキューの最古の実行待ちジョブ(`solid_queue_ready_executions`)の経過時間が `queue_latency_threshold`(既定 300 秒)を超える THEN system SHALL 「キュー名・遅延秒数・滞積件数」を含むアラートを生成する
2. WHEN あるキューの実行待ち件数が `queue_depth_threshold`(既定 1000)を超える THEN system SHALL 「キュー名・件数」を含むアラートを生成する
3. WHEN 滞留状態が継続している THEN system SHALL `alert_cooldown`(既定 900 秒)以内は同一キュー・同一種別の再通知をしない
4. WHEN 滞留が解消した(閾値以下に戻った)後に再度閾値超過した THEN system SHALL 改めて通知する

### US-4: スタックした(長時間実行)ジョブの検知
**User Story:** 走りっぱなしで終わらないジョブに気づきたい。

**受け入れ条件:**
1. WHEN あるジョブが claim されてから(`solid_queue_claimed_executions.created_at`)`stuck_job_threshold`(既定 600 秒)を超えて実行中 THEN system SHALL 「ジョブクラス名・キュー名・経過秒数」を含むアラートを生成する
2. WHEN 同一ジョブのスタックを通知済み THEN system SHALL cooldown 内は再通知しない

### US-5: ワーカー死活監視
**User Story:** ワーカー/ディスパッチャが落ちていて誰もジョブを処理していない状態を検知したい。

**受け入れ条件:**
1. WHEN 生存プロセス(`solid_queue_processes` の `last_heartbeat_at` が `worker_heartbeat_threshold`(既定 120 秒)以内)が 0 件 THEN system SHALL 「稼働ワーカーなし」の重大度 critical アラートを生成する
2. WHEN 直前まで生存していたワーカーの heartbeat が閾値超で途絶えた THEN system SHALL 「heartbeat 途絶」アラートを生成する
3. WHEN ワーカーが復帰した THEN system SHALL 次回以降、同アラートの cooldown をリセットする

### US-6: 通知の配信
**User Story:** Slack / メール / 任意のWebhook にアラートを飛ばしたい。

**受け入れ条件:**
1. WHEN アラートが生成される THEN system SHALL 設定された全 notifier に配信する
2. WHEN Slack notifier が設定されている THEN system SHALL Incoming Webhook URL へ整形済みメッセージ(重大度の絵文字・タイトル・詳細)を POST する
3. WHEN Webhook notifier が設定されている THEN system SHALL アラートを JSON ボディで POST する
4. WHEN Email notifier が設定されている THEN system SHALL ActionMailer 経由で宛先にメールを送る
5. WHEN ある notifier が例外を投げる THEN system SHALL それを捕捉してログに記録し、他の notifier の配信とアプリ本体を止めない
6. WHEN HTTP 配信が失敗(タイムアウト/非2xx) THEN system SHALL 最大2回までリトライし、それでも失敗ならログに記録する

### US-7: チェックの実行(スケジューリング)
**User Story:** 一定間隔で自動チェックしたい。手動でも叩けるとよい。

**受け入れ条件:**
1. WHEN 開発者が `QueuePulse.check!` を呼ぶ THEN system SHALL 1回分の全チェックを実行しアラートを配信する
2. WHEN `bin/rails queue_pulse:check` を実行する THEN system SHALL `QueuePulse.check!` と同等の処理を行う
3. WHEN 開発者が `QueuePulse::CheckJob` を Solid Queue の recurring task に登録する THEN system SHALL 定期的にチェックを実行できる
4. WHEN 1回のチェック処理が想定以上に長引く THEN system SHALL `check_timeout`(既定 25 秒)で打ち切り、次回チェックを妨げない
5. WHEN チェック中に予期せぬ例外が発生 THEN system SHALL それを捕捉・記録し、アプリ本体の動作に影響を与えない

### 非機能要件
1. system SHALL 監視対象アプリの本番動作に影響を与えない(読み取り専用クエリ・例外隔離)
2. system SHALL Ruby 3.1+ / Rails 7.1+ / solid_queue 1.0+ で動作する
3. system SHALL アラート重複排除の状態を `Rails.cache` に保存し、cache 不在でも(再通知が増えるだけで)壊れない
4. system SHALL 外部送信時の PII を最小化する(引数の生値は既定で含めない)
5. system SHALL 単体テストでチェックロジックを Solid Queue 実DB無しに検証できる(Source 抽象化)

---

## フェーズ2(検証後・概要のみ)
- ホスト型ダッシュボード(履歴メトリクス: スループット/処理時間/キュー滞留の推移可視化)
- gem が集計データをホストへ送信する agent モード
- Stripe サブスク課金、組織/メンバー管理
- AI 根本原因要約(失敗の error/backtrace を要約・対処提案)= プレミアム
- waitlist LP からの誘導
