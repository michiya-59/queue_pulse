# 🚀 QueuePulse 公開ガイド(初心者版・上から順にコピペするだけ)

> **このガイドの読み方**
> - 上から順に **パート1 → 5** をやるだけ。飛ばさない。考えない。
> - グレーの枠は **コマンド**。コピーして、ターミナル(Macの「ターミナル」アプリ)に貼り付けて Enter。
> - 各コマンドの後に **「✅ 成功の合図」** と **「❌ 詰まったら」** を書いてある。合図が出たら次へ。
> - 🖱️ マークは **マウスで操作(ブラウザ)** する手順。
>
> **全体像(これだけ覚える)**
> 1. GitHubにコードを置く → 2. 自分のPCで動作確認 → 3. RubyGemsで世界に公開 → 4. 宣伝ページを公開 → 5. 宣伝して反応を見る
>
> 所要時間: パート1〜3で約1時間、パート4〜5で半日。

---

## 🧰 始める前に:アカウントを2つ作る(初回だけ・10分)

すでに持っていれば飛ばしてOK。

1. 🖱️ **GitHub**(コードの保管・公開先): https://github.com/signup → メールで登録
2. 🖱️ **RubyGems**(gemの公開先): https://rubygems.org/sign_up → 登録 → **届いたメールのリンクをクリックして認証**(これを忘れると後で公開できません)

> この2つができたら下に進みます。今はまだ何も設定しなくてOK。

---

## パート1:GitHubにコードを置く(5分・コマンド3つ)

**やること:** 完成済みのコードを GitHub に公開する。

### 手順1-1. プロジェクトの場所に移動
```bash
cd /Users/e0195/重要/個人開発/queue_pulse
```
✅ 成功の合図: 何も表示されずプロンプトが戻る(エラーが出なければOK)。

### 手順1-2. GitHubにログイン(初回だけ)
```bash
gh auth login
```
そのあと、聞かれたら **キーボードの矢印キーで選んで Enter**:
- `? What account do you want to log into?` → **GitHub.com**
- `? What is your preferred protocol for Git operations?` → **HTTPS**
- `? Authenticate Git with your GitHub credentials?` → **Yes**
- `? How would you like to authenticate?` → **Login with a web browser**
- 画面に出た **8桁のコード**(例 `A1B2-C3D4`)をメモ → Enter → ブラウザが開く → コードを貼り付け → **Authorize** をクリック

✅ 成功の合図: ターミナルに `✓ Logged in as あなたの名前` と出る。
❌ 詰まったら: ブラウザが開かない場合は、表示されたURLを自分でブラウザに貼って開く。

### 手順1-3. リポジトリを作って公開
```bash
gh repo create queue_pulse --public --source=. --remote=origin --push \
  --description "Immediate alerting & metrics for Solid Queue — no migration, no Datadog."
```
✅ 成功の合図: `✓ Created repository あなたの名前/queue_pulse on GitHub` と、push 完了のメッセージ。
これで `https://github.com/あなたの名前/queue_pulse` がネット上に公開されました🎉
❌ 詰まったら: `name already exists` と出たら、すでに同名がある合図。`queue_pulse` の部分を `queue_pulse-app` 等に変えて再実行。

> 🖱️ 確認: ブラウザで `https://github.com/あなたの名前/queue_pulse` を開く。コードが見えればOK。
> 数分待つと「Actions」タブで自動テストが緑のチェック✓になります(放置でOK)。

---

## パート2:自分のPCで「本当に動く」か確認する(20分)

**やること:** 練習用のRailsアプリを作り、わざと失敗するジョブを動かして、QueuePulseが通知を出すか確かめる。
**公開前にここで自分の目で動作を見ておくと安心です。**

### 手順2-1. 通知の受け取り先(Slack)を用意する
🖱️ Slackの通知URL(Webhook)を作ります:
1. https://api.slack.com/apps を開く → **Create New App** → **From scratch**
2. 適当な名前(例 `QueuePulse`)を入れ、自分のワークスペースを選んで **Create App**
3. 左メニューの **Incoming Webhooks** → スイッチを **On**
4. 下の **Add New Webhook to Workspace** → 通知を受けたいチャンネルを選び **Allow**
5. 出てきた **Webhook URL**(`https://hooks.slack.com/services/...`)を **コピー**

> Slackを使っていない場合: 代わりに https://webhook.site を開くと、その場で使い捨ての受信URLがもらえます。そのURLを下の `SLACK_WEBHOOK_URL` に使えば、ブラウザ上で通知の中身を確認できます。

### 手順2-2. コピーしたURLを、ターミナルに記憶させる
下の `ここに貼る` を、手順2-1でコピーしたURLに置き換えて実行:
```bash
export SLACK_WEBHOOK_URL="ここに貼る"
```
✅ 成功の合図: 何も表示されずプロンプトが戻る。
（このターミナルを閉じると消えます。閉じたらこの手順をやり直してください）

### 手順2-3. 練習用Railsアプリを作る
```bash
cd /tmp
rails new qp_demo --skip-test --database=sqlite3
cd qp_demo
bin/rails solid_queue:install
bin/rails db:prepare
```
✅ 成功の合図: 最後に `qp_demo` の中にファイルが生成され、エラーなくプロンプトが戻る。
❌ 詰まったら: `rails: command not found` なら先に `gem install rails` を実行。

### 手順2-4. QueuePulseを組み込む
まず、Gemfileの一番下に2行追加します。下のコマンドをそのまま実行(自動で追記します):
```bash
cat >> Gemfile <<'RUBY'

gem "queue_pulse", path: "/Users/e0195/重要/個人開発/queue_pulse"
RUBY
bundle install
```
✅ 成功の合図: `Bundle complete!` と表示される。

次に、設定ファイルを作ります。下をそのまま実行(ファイルを自動作成します):
```bash
cat > config/initializers/queue_pulse.rb <<'RUBY'
QueuePulse.configure do |config|
  config.add_notifier QueuePulse::Notifiers::Slack.new(webhook_url: ENV["SLACK_WEBHOOK_URL"])
  config.environment_label = Rails.env
  config.queue_latency_threshold = 5   # 検証用に短く
  config.stuck_job_threshold     = 5
end
RUBY
```
✅ 成功の合図: プロンプトが戻る。

### 手順2-5. わざと失敗するジョブを作る
下をそのまま実行(ジョブを自動作成します):
```bash
cat > app/jobs/boom_job.rb <<'RUBY'
class BoomJob < ApplicationJob
  queue_as :default
  def perform
    raise "intentional boom for QueuePulse test"
  end
end
RUBY
```

### 手順2-6. 動かして確認(ターミナルを2つ使います)

**ターミナル①(ワーカーを動かし続ける)** — 今のターミナルでそのまま:
```bash
bin/jobs
```
✅ 成功の合図: ログが流れ始め、起動したまま止まる(これは正常。閉じないでこのまま放置)。

**ターミナル②(新しいタブ/ウィンドウを開く)** — Macなら `Cmd+T` で新規タブ:
```bash
cd /tmp/qp_demo
export SLACK_WEBHOOK_URL="ここに貼る"        # ① と同じURLをもう一度
bin/rails runner 'BoomJob.perform_later'    # 失敗するジョブを投入
sleep 6
bin/rails queue_pulse:check                 # チェックを手動実行
```
✅ **成功の合図(ここがゴール):** ターミナル②に `[QueuePulse] delivered 1 alert(s)` と表示され、**Slack(またはwebhook.site)に 🔴 Job failed: BoomJob の通知が届く。**

これが出たら「実アプリで本当に動く」ことが確認できました🎉
❌ 詰まったら:
- 通知が来ない → ターミナル①の `bin/jobs` が動いたままか確認。`SLACK_WEBHOOK_URL` をターミナル②でも設定したか確認。
- `delivered 0` → 6秒待っても失敗が記録されていないだけ。もう一度 `bin/rails queue_pulse:check` を実行。

### 手順2-7. 後片付け
ターミナル①で `Ctrl+C`(ワーカー停止)→ どちらのターミナルでも:
```bash
cd /tmp && rm -rf qp_demo
```

---

## パート3:RubyGemsに公開する(世界中が `gem install` できる)(10分)

**やること:** gemをRubyGemsに登録し、誰でも使えるようにする。

### 手順3-1. プロジェクトに戻る
```bash
cd /Users/e0195/重要/個人開発/queue_pulse
```

### 手順3-2. 名前が空いているか確認
```bash
gem search -r '^queue_pulse$'
```
✅ 空いている合図: **何も表示されない**(または該当なし)。→ そのまま次へ。
❌ 既に表示されたら: 名前が取られています。下の「名前を変える場合」を実施してから次へ。

<details><summary>📛 名前を変える場合だけ開く</summary>

`queue_pulse` を別名(例 `solid_queue_pulse`)にします。コマンド1つで置換:
```bash
NEW=solid_queue_pulse
sed -i '' "s/queue_pulse/$NEW/g" queue_pulse.gemspec
git mv queue_pulse.gemspec "$NEW.gemspec"
```
(`module QueuePulse` は変えなくてOK。gem名だけ変わります)
</details>

### 手順3-3. RubyGemsにログイン(初回だけ)
```bash
gem signin
```
聞かれたら、RubyGemsの **メール / パスワード** を入力。MFAを設定していれば **6桁コード** も入力。
✅ 成功の合図: `Signed in.` と表示される。
❌ 詰まったら: アカウント登録メールの**認証リンクを踏んでいない**と弾かれます。メールを確認。

### 手順3-4. 公開する
```bash
gem build queue_pulse.gemspec
gem push queue_pulse-0.1.0.gem
```
✅ 成功の合図: `Successfully registered gem: queue_pulse (0.1.0)` と表示される。
これで `https://rubygems.org/gems/queue_pulse` に公開されました🎉
❌ 詰まったら: `403` が出たら、`gem signin` のやり直し or メール認証を確認。

> 🖱️ 確認: ブラウザで `https://rubygems.org/gems/queue_pulse` を開く。表示されればOK。

---

## パート4:宣伝用ページ(LP)を公開する(15分)

**やること:** `landing/index.html` をネットに出し、登録メールを集められるようにする。

### 手順4-1. 登録フォームの送信先を作る(Formspree)
🖱️ メール登録を受け取る箱を用意します:
1. https://formspree.io/ で登録(GitHubアカウントでログイン可)
2. **+ New Form** → 名前を付けて作成
3. 表示された送信先URL(`https://formspree.io/f/xxxxxxx`)をコピー

### 手順4-2. LPにそのURLを貼る
下の `フォームURL` を手順4-1のURLに置き換えて実行(自動で書き換えます):
```bash
cd /Users/e0195/重要/個人開発/queue_pulse
sed -i '' 's|https://formspree.io/f/your-id|フォームURL|' landing/index.html
```
✅ 成功の合図: プロンプトが戻る。

### 手順4-3. Vercelで公開する
```bash
npm install -g vercel        # 初回だけ。少し時間がかかる
cd /Users/e0195/重要/個人開発/queue_pulse/landing
vercel
```
聞かれたら基本 **Enter連打でOK**(初回はブラウザでVercelログインを求められる→ GitHubで許可)。
✅ 成功の合図: `Production: https://xxxx.vercel.app` のようなURLが表示される。**そのURLがあなたのLP**🎉
❌ 詰まったら: `npm: command not found` なら https://nodejs.org から Node.js を入れる。

> 🖱️ 確認: 表示されたURLをブラウザで開く。ページが見え、メール入力して送信 → Formspreeに届けばOK。

---

## パート5:発信して「需要があるか」確かめる(★ここが本番)

**やること:** 作ったものを開発者に見せて、反応(スター・登録)を集める。
**コードが完成しても、欲しい人がいるかはここで初めて分かります。**

### 手順5-1. まず1か所に投稿してみる(r/rails)
🖱️ Redditの r/rails に投稿:
1. https://www.reddit.com/r/rails/ → **Create Post**
2. タイトルと本文に下をコピペ(URLは自分のGitHub/LPに):

> **タイトル:** I built an open-source gem that adds failure alerting to Solid Queue
>
> **本文:** Rails 8's Solid Queue has no built-in alerting — Mission Control lets you *look* at jobs but won't tell you when they fail, stall, or back up. Datadog felt like overkill for my app, so I built **QueuePulse**: it reads Solid Queue's tables (no migration, no extra service) and pings Slack/email/webhook the moment something breaks.
> GitHub: `https://github.com/あなたの名前/queue_pulse`
> It installs in 2 minutes. Would love feedback 🙏

### 手順5-2. 慣れてきたら他にも(同じ文面でOK)
- 🖱️ **Ruby Weekly**: https://rubyweekly.com/ の下部「Suggest a link」にGitHub URLを送る(Rails層に直接届く)
- 🖱️ **X (Twitter)**: デモのスクショ付きで投稿、`#RubyOnRails` を付ける
- 🖱️ **Dev.to**: 「Solid Queue has no alerting, so I built QueuePulse」というタイトルで記事(検索流入の資産になる)

### 手順5-3. 2〜4週間、数字を見る
下の数字を週1で記録:
| 見る数字 | どこで見る |
|---|---|
| GitHubスター数 | リポジトリのページ右上 |
| gemダウンロード数 | `https://rubygems.org/gems/queue_pulse` |
| メール登録数 | Formspreeの管理画面 |

### 手順5-4. 次の一手を決める(判断の目安)
- 🟢 **メール登録50件以上 / 「これ欲しかった」の声** → 有料版(ホスト型ダッシュボード)を作る価値あり。私に「フェーズ2を始めて」と言ってください。
- 🟡 **そこそこ反応** → 通知先や機能を足して、もう一度発信。
- 🔴 **ほぼ反応なし** → 落ち込まなくてOK。同じ土台で別のRailsの悩みに作り替えられます(損失は最小設計)。私に相談してください。

---

## ❓ よくある質問
- **Q. お金はかかる?** → GitHub・RubyGems・Formspree・Vercel すべて無料枠で始められます。独自ドメインだけ任意で年1,000〜2,000円ほど。
- **Q. 途中で間違えた/閉じてしまった** → どのパートも最初からやり直して大丈夫です。コードは壊れません。
- **Q. 名前(作者名)を自分のものにしたい** → 公開後でOK。`queue_pulse.gemspec` の `spec.authors` を自分の名前に変えて、`version.rb` を `0.1.1` に上げ、パート3-4をもう一度。
- **Q. 一緒にやってほしい** → このチャットで `! gh auth login` のように `!` を付けて打つと、その場で実行できます。ログイン後の `gh repo create` や `gem push` は私がコマンドを流せます。

---

### まず最初にやること
**パート1の手順1-1から、順番にコピペしていってください。** 詰まったら、出たエラーをそのまま私に貼ってくれれば一緒に直します。
