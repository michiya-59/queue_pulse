# QueuePulse 公開・検証 完全手順書

> 目的: 作り終えた gem を ①GitHub公開 → ②RubyGems公開 → ③実Railsアプリで動作確認 →
> ④LP公開 → ⑤発信して需要検証、までを迷わず実行する。
> 所要: ①②③で約1〜2時間、④⑤で半日。コマンドはコピペで動くようにしてある。
>
> ⚠️ 認証(GitHub / RubyGems ログイン)は **あなた自身の操作が必要**。該当箇所に「🔑要ログイン」と明記。
> このセッション中に実行したい場合は、プロンプトに `! コマンド` と打てばここで実行できる。

---

## 事前確認(✅ すでに完了済み)

私の方で以下を検証済み。あなたは確認するだけでOK:
- [x] gem がビルドできる(`gem build queue_pulse.gemspec` 成功・警告なし)
- [x] 単体テスト 34件 + **実Solid Queueスキーマに対する統合テスト 6件**、計40件すべてパス
- [x] アダプタが solid_queue 1.4.0 の実テーブル/カラム/JSONエラー形式に一致

ローカルで再確認するなら:
```bash
cd queue_pulse
bundle install
bundle exec rake test     # 40 runs, 0 failures を確認
gem build queue_pulse.gemspec
```

---

## STEP 0: 公開前のプレースホルダ差し替え(5分・必須)

実名・URLを自分のものに直す。対象ファイルと箇所:

1. **`queue_pulse.gemspec`**
   - `spec.authors` … 自分の名前/ハンドル
   - `spec.email`(無ければ追加: `spec.email = ["you@example.com"]`)
   - `spec.homepage` … 下記で決めるGitHub URL or 独自ドメイン
2. **`README.md`** … GitHub URL、`https://queuepulse.dev`(LPのURL)を自分のものに
3. **`landing/index.html`** … `<form action="...">` を自分のフォーム送信先に(STEP 4参照)、GitHub URL、ドメイン
4. **`LICENSE.txt`** … `Copyright (c) 2026 <あなたの名前>`

> gem名 `queue_pulse` が RubyGems で空いているか確認:
> ```bash
> gem search -r '^queue_pulse$'      # 出力が空 = 空いている / 既存表示 = 改名が必要
> ```
> 取られていたら、`queue_pulse` を別名(例 `solid_queue_pulse` / `sq_pulse`)に一括置換:
> gemspec の `spec.name`、ディレクトリ名は変えず module 名 `QueuePulse` はそのままでOK
> (gem名と require パスだけ合わせる。`lib/queue_pulse.rb` の require 名に注意)。

---

## STEP 1: GitHub 公開 🔑要ログイン

### 1-1. GitHub CLI にログイン(初回のみ)
```bash
gh auth login          # ブラウザが開く。GitHub.com → HTTPS → ブラウザ認証 を選ぶ
gh auth status         # Logged in to github.com と出ればOK
```

### 1-2. リポジトリ作成 & push
`queue_pulse/` は既に git 初期化・初回コミット済み。リモートを作って push するだけ:
```bash
cd queue_pulse
gh repo create queue_pulse --public --source=. --remote=origin \
  --description "Immediate alerting & metrics for Solid Queue — no migration, no Datadog." --push
```
- 完了後、`https://github.com/<あなた>/queue_pulse` が公開される
- CI(`.github/workflows/ci.yml`)が自動で走り、Ruby 3.1/3.2/3.3 でテストが緑になることを確認

### 1-3. リポジトリの体裁(任意・推奨)
- About欄に topics: `rails`, `solid-queue`, `activejob`, `monitoring`, `ruby-gem`
- README上部にCIバッジを追加:
  ```markdown
  ![CI](https://github.com/<あなた>/queue_pulse/actions/workflows/ci.yml/badge.svg)
  ```

---

## STEP 2: RubyGems 公開 🔑要ログイン

### 2-1. アカウント & ログイン(初回のみ)
1. https://rubygems.org でアカウント作成(MFA有効化を推奨/gemspecで必須化済み)
2. ターミナルからサインイン:
   ```bash
   gem signin            # メール/パスワード/MFAコードを入力
   ```

### 2-2. 公開
```bash
cd queue_pulse
gem build queue_pulse.gemspec          # queue_pulse-0.1.0.gem ができる
gem push queue_pulse-0.1.0.gem         # RubyGemsへ公開
```
- 数分で `https://rubygems.org/gems/queue_pulse` に出る
- 確認: 新しいディレクトリで `gem install queue_pulse` が通るか

### 2-3. バージョン運用(今後)
- コードを直したら `lib/queue_pulse/version.rb` を上げ、`CHANGELOG.md` に追記 → `gem build` → `gem push`
- git tag も切る: `git tag v0.1.0 && git push --tags`

> 💡 公開を急がないなら、STEP 3(実アプリ検証)を先に済ませてから push してもよい。

---

## STEP 3: 実Railsアプリでの動作確認(最重要・実機検証)

私はテスト環境(in-memory)で検証済みだが、**実際に稼働するワーカー込みで通すのはここが初めて**。
新規のRails 8アプリで「わざと失敗するジョブ」を流し、Slackに通知が来ることを確認する。

### 3-1. 検証用アプリを作る
```bash
cd /tmp
rails new qp_demo --skip-test --database=sqlite3
cd qp_demo
bin/rails solid_queue:install      # Solid Queue を導入(config/queue.yml, db/queue_schema 等)
bin/rails db:prepare
```

### 3-2. QueuePulse を組み込む(公開前は path 指定で)
```ruby
# Gemfile
gem "solid_queue"
gem "queue_pulse", path: "/Users/e0195/重要/個人開発/queue_pulse"   # 公開後は path: を消すだけ
```
```bash
bundle install
```
```ruby
# config/initializers/queue_pulse.rb
QueuePulse.configure do |config|
  config.add_notifier QueuePulse::Notifiers::Slack.new(webhook_url: ENV["SLACK_WEBHOOK_URL"])
  config.environment_label = Rails.env
  # 検証を早くするため閾値を小さく
  config.queue_latency_threshold = 5
  config.stuck_job_threshold     = 5
end
```

> Slack Incoming Webhook URL の作り方: Slack → Apps → "Incoming Webhooks" → チャンネル選択 → URL発行。
> それを `export SLACK_WEBHOOK_URL=https://hooks.slack.com/...` で環境変数に。
> (Slackが無ければ検証は Webhook notifier + `https://webhook.site` の使い捨てURLでもOK)

### 3-3. わざと失敗するジョブを用意
```ruby
# app/jobs/boom_job.rb
class BoomJob < ApplicationJob
  queue_as :default
  def perform = raise "intentional boom for QueuePulse test"
end
```

### 3-4. ワーカーを起動して失敗を発生させる
ターミナルA(ワーカー):
```bash
SLACK_WEBHOOK_URL=https://hooks.slack.com/... bin/jobs    # Solid Queue ワーカー起動
```
ターミナルB(ジョブ投入 → チェック実行):
```bash
bin/rails runner 'BoomJob.perform_later'     # 失敗ジョブを投入(数秒で failed に入る)
sleep 5
SLACK_WEBHOOK_URL=https://hooks.slack.com/... bin/rails queue_pulse:check
# → "[QueuePulse] delivered N alert(s)" と表示され、Slackに 🔴 Job failed が届けば成功
```

### 3-5. 定期実行に載せる(本番想定)
```yaml
# config/recurring.yml
queue_pulse_check:
  class: QueuePulse::CheckJob
  schedule: every minute
```
これで毎分自動チェックされる。✅ ここまで通れば「実アプリで動く」ことが実証完了。

### 3-6. 後片付け
```bash
cd /tmp && rm -rf qp_demo
```

---

## STEP 4: ランディングページ(LP)公開 + フォーム接続

`landing/index.html` を公開し、waitlist登録を受けられるようにする。

### 4-1. フォーム送信先を用意(無料・どれか1つ)
- **Formspree**(最簡単): https://formspree.io で登録 → フォーム作成 → `https://formspree.io/f/xxxx` を取得
  → `landing/index.html` の `<form action="...">` をそのURLに差し替え
- **Tally / Buttondown / ConvertKit** でも可(メール文化なら Buttondown が後の配信に便利)

### 4-2. デプロイ(どれか1つ)
- **GitHub Pages**(無料・最速):
  ```bash
  # landing/ を公開する。例: docs/ に置く運用、または gh-pages ブランチ
  # 手早くやるなら Settings → Pages → Source: main /(root) で landing を index にする調整が要る。
  # シンプルには Vercel/Netlify が楽(下記)
  ```
- **Vercel**(推奨・独自ドメイン簡単):
  ```bash
  npm i -g vercel
  cd landing && vercel        # 案内に従う。数十秒で https://xxx.vercel.app が発行される
  ```
- **Netlify**: netlify.com にディレクトリをドラッグ&ドロップでも可

### 4-3. 独自ドメイン(任意)
- `queuepulse.dev` 等を取得 → Vercel/Netlify に紐付け。README/LP のURLを更新。

---

## STEP 5: 発信して需要を検証(★最重要)

ここが本番。**コードの完成 ≠ 需要の証明**。実際に開発者の反応を測る。

### 5-1. 出す場所(無料・開発者が集まる)
| 媒体 | やり方 | 効果 |
|---|---|---|
| **Ruby Weekly** | https://rubyweekly.com/ の "suggest a link" でGitHub URLを送る | Rails層に直撃 |
| **r/rails** | Redditで「I built an open-source alerting gem for Solid Queue」 | 当事者が多い |
| **r/ruby** | 同上 | 補完 |
| **Dev.to** | 「Solid Queue has no alerting — so I built QueuePulse」記事 | SEO資産になる |
| **Hacker News** | Show HN: QueuePulse — alerting for Rails Solid Queue | 当たれば爆発 |
| **X / Bluesky** | デモGIF付きで投稿、#RubyOnRails | 拡散 |
| **Rails Discord / 各種Slack** | #gems や #show-and-tell に | 初期ユーザー |

### 5-2. 投稿テンプレ(コピペ可・調整して)
> **タイトル**: Show HN / r/rails: QueuePulse — Solid Queue が持っていない「ジョブ失敗の即時通知」を足すgem
>
> Rails 8標準の Solid Queue は、公式の Mission Control にアラートも履歴メトリクスもありません。
> ジョブが失敗しても気づけず、かといって Datadog は小規模には過剰。
> そこで、Solid Queueのテーブルを読むだけ(マイグレーション不要)で、失敗・滞留・スタック・ワーカー死を
> Slack/メール/Webhookに即通知するOSS gemを作りました。
> GitHub: <URL> / 2分で導入できます。フィードバック歓迎です🙏

### 5-3. 測る指標(2〜4週間)と判断ゲート
| 指標 | 計測 | Phase 2(課金)に進む目安 |
|---|---|---|
| GitHub Star | リポジトリ | 100+ で関心あり |
| gem ダウンロード | rubygems.org/gems/queue_pulse | 週次で伸びる |
| waitlist登録 | フォーム集計 | **50+ で本物の需要シグナル** |
| Issue/反応の質 | 「これ欲しかった」「課金するから〇〇して」 | 質的に強い声 |

- 🟢 **反応が強い** → フェーズ2(ホスト型ダッシュボード+Stripe+AI要約)へ。`docs/requirements.md` のフェーズ2を起こす。
- 🟡 **そこそこ** → 機能追加(対応通知先・メトリクス)して再発信。
- 🔴 **薄い** → 同じ基盤で別のRailsの痛みにピボット(`research/00_FINAL_DECISION.md` の検証ファースト戦略どおり、損失は最小)。

---

## セキュリティ/運用の注意
- **Webhook URL・APIキーは絶対にコミットしない**(必ずENV経由。`.gitignore` 済み)
- gem は読み取り専用クエリのみ・例外隔離済み。だが本番投入前に STEP 3 で必ず実機確認を。
- RubyGems は MFA 必須化済み。サインインデバイスを無くさないこと。

## トラブルシュート
- `gem push` で 403 → `gem signin` 後にMFA、メール認証済みか確認。
- CIが赤 → `bundle exec rake test` をローカルで再現。Ruby版差なら `.github/workflows/ci.yml` の matrix を調整。
- 実アプリで通知が来ない → ①`bin/jobs` 起動中か ②`failed_executions` に行が入ったか(`bin/rails runner 'p SolidQueue::FailedExecution.count'`)③ENVのWebhook URL ④閾値を小さくしたか。

---

## いま着手する順番(おすすめ)
1. **STEP 3(実アプリ検証)** を先にやる ← 公開前に「本当に動く」を自分の目で確認
2. STEP 0 のプレースホルダ差し替え
3. STEP 1(GitHub)→ STEP 2(RubyGems)
4. STEP 4(LP)→ STEP 5(発信・検証)
