# 🚀 QueuePulse 公開ガイド(初心者版・上から順にコピペするだけ)

> **このガイドの読み方**
> - 上から順に **パート1 → 5** をやるだけ。飛ばさない。考えない。
> - グレーの枠は **コマンド**。コピーして、ターミナル(Macの「ターミナル」アプリ)に貼り付けて Enter。
> - 各コマンドの後の **「✅ 成功の合図」** が出たら次へ。**「❌ こう出たら」** は対処法。
> - 🖱️ マークは **ブラウザでマウス操作** する手順。
>
> **全体像(これだけ)**
> 1. GitHubに置く → 2. RubyGemsで公開 → 3. 自分のPCで動作確認 → 4. 宣伝ページ公開 → 5. 発信して反応を見る
>
> 所要: パート1〜3で約1時間、パート4〜5で半日。すべて無料枠で始められます。
>
> 💡 **動作確認(パート3)について:** このgemは、私(Claude)が **本物のRailsアプリ＋本物のSolid Queue** で
> 失敗ジョブを検知・通知できることを **すでに確認済み** です。パート3はあなたの環境でも念のため確かめる手順です。

---

## 🧰 始める前に:アカウントを2つ作る(初回だけ・10分)

すでに持っていれば飛ばしてOK。

1. 🖱️ **GitHub**(コードの公開先): https://github.com/signup
2. 🖱️ **RubyGems**(gemの公開先): https://rubygems.org/sign_up → 登録 → **届いたメールのリンクをクリックして認証**(これを忘れると後で公開できません)

---

## パート1:GitHubにコードを置く(5分)

### 1-1. プロジェクトの場所に移動
```bash
cd /Users/e0195/重要/個人開発/queue_pulse
```
✅ エラーが出なければOK。

### 1-2. GitHubにログイン(初回だけ)
```bash
gh auth login
```
矢印キーで選んで Enter:
- `What account…` → **GitHub.com**
- `protocol…` → **HTTPS**
- `Authenticate Git…` → **Yes**
- `How would you like to authenticate?` → **Login with a web browser**
- 表示された **8桁コード** をメモ → Enter → ブラウザでコードを貼り付け → **Authorize**

✅ `✓ Logged in as あなたの名前` と出ればOK。

### 1-3. リポジトリを作って公開
```bash
gh repo create queue_pulse --public --source=. --remote=origin --push \
  --description "Immediate alerting & metrics for Solid Queue — no migration, no Datadog."
```
✅ `✓ Created repository …/queue_pulse` と push 完了メッセージ。→ `https://github.com/あなた/queue_pulse` が公開🎉
❌ `name already exists` → `queue_pulse` を `queue_pulse-app` 等に変えて再実行。

---

## パート2:RubyGemsに公開する(10分)

### 2-1. プロジェクトにいることを確認
```bash
cd /Users/e0195/重要/個人開発/queue_pulse
```

### 2-2. 名前が空いているか確認
```bash
gem search -r '^queue_pulse$'
```
✅ **何も表示されない** = 空いている。そのまま次へ。
❌ 既に表示された → 下の「名前を変える」を実施。

<details><summary>📛 名前を変える場合だけ開く</summary>

```bash
NEW=solid_queue_pulse
sed -i '' "s/queue_pulse/$NEW/g" queue_pulse.gemspec README.md
git mv queue_pulse.gemspec "$NEW.gemspec"
```
以後この手順の `queue_pulse` を新しい名前に読み替えてください。
</details>

### 2-3. RubyGemsにログイン(初回だけ)
```bash
gem signin
```
RubyGemsの **メール / パスワード**(設定していれば **6桁コード**)を入力。
✅ `Signed in.` と出ればOK。
❌ 弾かれる → 登録メールの **認証リンク** を踏んだか確認。

### 2-4. 公開する
```bash
gem build queue_pulse.gemspec
gem push queue_pulse-0.1.0.gem
```
✅ `Successfully registered gem: queue_pulse (0.1.0)` → `https://rubygems.org/gems/queue_pulse` に公開🎉
❌ `403` → `gem signin` のやり直し or メール認証を確認。

---

## パート3:自分のPCで動作確認する(20分)

**やること:** 練習用のRailsアプリを作り、失敗ジョブを記録して、QueuePulseがSlackにアラートをくれるかをPC上で確認する。

> ⚠️ **前回ここで詰まった原因(解決済み):** ① インストールコマンドは `solid_queue:install` ではなく
> **`generate solid_queue:install`** が正解 ② solid_queue を **先にGemfileに入れてから** 実行する必要がある。
> 以下はその点を直した、私が実機で通したとおりのコマンドです。

### 3-1. Slackの通知URL(Webhook)を用意する
🖱️:
1. https://api.slack.com/apps → **Create New App** → **From scratch**
2. 名前(例 `QueuePulse`)を入れ、自分のワークスペースを選び **Create App**
3. 左メニュー **Incoming Webhooks** → スイッチを **On**
4. 下の **Add New Webhook to Workspace** → チャンネルを選び **Allow**
5. 出てきた **Webhook URL**(`https://hooks.slack.com/services/...`)を **コピー**

> Slackが無ければ: https://webhook.site を開くと使い捨ての受信URLがもらえます。それを下の `SLACK_WEBHOOK_URL` に使えば、ブラウザで通知の中身を確認できます。

### 3-2. 練習用Railsアプリを作る
```bash
cd /tmp
rails new qp_demo --skip-test --database=sqlite3
cd qp_demo
```
✅ `qp_demo` が作られ、エラーなくプロンプトが戻る。
❌ `rails: command not found` → 先に `gem install rails` を実行。

### 3-3. solid_queue と queue_pulse を追加する
下をそのまま実行(Gemfileに2行追記して bundle):
```bash
cat >> Gemfile <<'RUBY'

gem "solid_queue"
gem "queue_pulse"
RUBY
bundle install
```
✅ `Bundle complete!` と表示される。

### 3-4. Solid Queue をセットアップする(ここが前回の修正点)
```bash
bin/rails generate solid_queue:install
bin/rails db:prepare
bin/rails runner 'load Rails.root.join("db/queue_schema.rb").to_s'
```
✅ 3つともエラーなく終わる。最後のコマンドで Solid Queue 用のテーブルが練習用DBに作られます。
（確認したい人だけ: `bin/rails runner 'puts ActiveRecord::Base.connection.tables.grep(/solid_queue/).count'` → `11` と出ればOK）

### 3-5. QueuePulse の設定ファイルを作る
下をそのまま実行(ファイルを自動作成):
```bash
cat > config/initializers/queue_pulse.rb <<'RUBY'
QueuePulse.configure do |config|
  config.add_notifier QueuePulse::Notifiers::Slack.new(webhook_url: ENV["SLACK_WEBHOOK_URL"])
  config.environment_label = Rails.env
end
RUBY
```

### 3-6. 動作確認(コマンド1つ・ターミナル1つでOK)
まず、3-1でコピーしたURLを記憶させる(`ここに貼る` を置き換え):
```bash
export SLACK_WEBHOOK_URL="ここに貼る"
```
次に、下をそのまま実行。これは「①一度チェックして基準を作る → ②わざと失敗を1件記録する → ③もう一度チェックして検知させる」を自動でやります:
```bash
bin/rails runner '
QueuePulse.check!                                   # ① 基準づくり(初回は通知なしが正常)
job = SolidQueue::Job.create!(class_name: "ChargeCustomerJob", queue_name: "billing",
                              created_at: Time.now, updated_at: Time.now)
SolidQueue::FailedExecution.create!(job: job, created_at: Time.now,
  error: { "exception_class" => "Stripe::APIError", "message" => "gateway timeout" })
alerts = QueuePulse.check!                           # ② 失敗を検知して通知
puts "通知した件数: #{alerts.size}"
'
```
✅ **成功の合図(ゴール):** `通知した件数: 1` と表示され、**Slack(またはwebhook.site)に 🔴 Job failed: ChargeCustomerJob の通知が届く。**
これでgemが動くことを自分の目で確認できました🎉
❌ `通知した件数: 0` → もう一度同じコマンドを実行(基準づくりの直後だと0になることがあります)。
❌ Slackに来ない → `echo $SLACK_WEBHOOK_URL` でURLが入っているか確認。空ならexportし直す。

### 3-7. 後片付け
```bash
cd /tmp && rm -rf qp_demo
```

> 📘 補足(本番で使うとき): 実運用では `config/recurring.yml` に下を足すと、ワーカーが毎分自動でチェックします。
> ```yaml
> queue_pulse_check:
>   class: QueuePulse::CheckJob
>   schedule: every minute
> ```
> 重複通知を正しく抑えるには、共有キャッシュ(Rails 8 標準の Solid Cache 等)を使ってください
> (`Rails.cache` が無い場合はメモリ上で代用しますが、プロセスをまたぐと基準が引き継がれません)。

---

## パート4:宣伝用ページ(LP)を公開する(15分)

### 4-1. 登録フォームの送信先を作る(Formspree)
🖱️:
1. https://formspree.io/ で登録(GitHubでログイン可)
2. **+ New Form** → 作成
3. 表示された `https://formspree.io/f/xxxxxxx` をコピー

### 4-2. LPにそのURLを貼る(`フォームURL` を置き換え)
```bash
cd /Users/e0195/重要/個人開発/queue_pulse
sed -i '' 's|https://formspree.io/f/your-id|フォームURL|' landing/index.html
```
✅ プロンプトが戻る。

### 4-3. Vercelで公開
```bash
npm install -g vercel
cd /Users/e0195/重要/個人開発/queue_pulse/landing
vercel
```
聞かれたら基本 **Enter連打**。初回はブラウザでVercelログイン(GitHubで許可)。
✅ `Production: https://xxxx.vercel.app` が表示される。**それがあなたのLP**🎉
❌ `npm: command not found` → https://nodejs.org から Node.js を入れる。

---

## パート5:発信して「需要があるか」確かめる(★本番)

### 5-1. まず r/rails に投稿(🖱️)
https://www.reddit.com/r/rails/ → **Create Post** → 下をコピペ(URLは自分のもの):

> **タイトル:** I built an open-source gem that adds failure alerting to Solid Queue
>
> **本文:** Rails 8's Solid Queue has no built-in alerting — Mission Control lets you *look* at jobs but won't tell you when they fail, stall, or back up. Datadog felt like overkill, so I built **QueuePulse**: it reads Solid Queue's tables (no migration, no extra service) and pings Slack/email/webhook the moment something breaks.
> GitHub: `https://github.com/あなた/queue_pulse` — installs in 2 minutes. Feedback welcome 🙏

### 5-2. 慣れたら他にも(同じ文面でOK)
- 🖱️ **Ruby Weekly**: https://rubyweekly.com/ 下部「Suggest a link」にGitHub URLを送る
- 🖱️ **Dev.to**: 「Solid Queue has no alerting, so I built QueuePulse」で記事
- 🖱️ **X (Twitter)**: デモのスクショ付き、`#RubyOnRails`

### 5-3. 2〜4週間、数字を見る(週1で記録)
| 見る数字 | どこ |
|---|---|
| GitHubスター | リポジトリ右上 |
| gem DL数 | `https://rubygems.org/gems/queue_pulse` |
| メール登録数 | Formspree管理画面 |

### 5-4. 次の一手(判断の目安)
- 🟢 **登録50件以上 / 「欲しかった」の声** → 有料版(ホスト型)を作る価値あり。私に「フェーズ2を始めて」と言ってください。
- 🟡 **そこそこ** → 機能・通知先を足して再発信。
- 🔴 **反応薄い** → 同じ土台で別のRailsの悩みに作り替え。私に相談を。

---

## ❓ よくある質問
- **Q. お金は?** → GitHub / RubyGems / Formspree / Vercel すべて無料枠でOK。独自ドメインだけ任意。
- **Q. 間違えた/閉じた** → どのパートも最初からやり直して大丈夫。コードは壊れません。
- **Q. 一緒にやって** → このチャットで `! gh auth login` のように `!` を付けて打てば、その場で実行できます。ログイン後の `gh repo create` や `gem push` は私がコマンドを流せます。

### まず最初にやること
**パート1の手順1-1から順にコピペ。** 詰まったら、出たエラーをそのまま私に貼ってください。一緒に直します。
