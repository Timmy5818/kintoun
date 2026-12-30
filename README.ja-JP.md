<div align="center">

<img src="docs/logo.png" width="128" alt="Kumohane AI">

# Kumohane AI

**すべての AI ツールを、Siri AI 風のひとつのウィンドウに。**<br>
Claude Code、GitHub Copilot、Google Antigravity、SSH 経由のサーバー上の AI ツール、そして OpenAI 互換の API を、Windows と macOS のネイティブアプリでまとめて使えます。

<p>
  <a href="https://github.com/Timmy5818/kumohane-ai/releases/latest"><img alt="最新リリース" src="https://img.shields.io/github/v/release/Timmy5818/kumohane-ai?label=DOWNLOAD&logo=github&style=for-the-badge"></a>
  <img alt="対応プラットフォーム" src="https://img.shields.io/badge/Windows%20%7C%20macOS-x64%20%26%20Apple%20silicon-0A84FF?style=for-the-badge">
  <img alt="対応言語" src="https://img.shields.io/badge/UI-21%20languages-BF5AF2?style=for-the-badge">
</p>

<p>
この README は次の言語でもご覧いただけます：
<a href="./README.md">🇺🇸 English</a> ·
<a href="./README.zh-TW.md">🇹🇼 繁體中文</a> ·
<a href="./README.zh-CN.md">🇨🇳 简体中文</a> ·
<a href="./README.ko-KR.md">🇰🇷 한국어</a> ·
<a href="./README.es-ES.md">🇪🇸 Español</a> ·
<a href="./README.fr-FR.md">🇫🇷 Français</a> ·
<a href="./README.de-DE.md">🇩🇪 Deutsch</a> ·
<a href="./README.pt-BR.md">🇧🇷 Português</a> ·
<a href="./README.ru-RU.md">🇷🇺 Русский</a>
</p>

<img src="docs/screenshots/ja/chat.png" width="860" alt="Kumohane AI のチャットウィンドウ">

</div>

---

**Kumohane AI**（雲羽、*「雲の羽」*）は、普段使っている AI ツールに接続し、それらを **Siri AI の見た目と操作感を手本にした**すっきりしたひとつの画面にまとめるデスクトップアプリです。半透明の Liquid Glass ウィンドウ、どこからでも呼び出せるクイック質問バー、macOS ネイティブのコントロールを備えています。

AI ツールを置き換えるものではなく、新しいアカウントも必要ありません。すでに入っている `claude`、`copilot`、`agy` のコマンドラインツールを、このコンピュータ上、または **SSH 経由でリモートマシン上**で実行し、ターミナルで始めた会話も含めて表示します。

* 💬 **すべての AI をひとつのサイドバーに**：Claude Code、GitHub Copilot、Google Antigravity、SSH サーバー、OpenAI 互換の URL
* 🌐 **SSH リモート**：ターミナルを開かずに、VPS 上で動く Claude Code とチャット
* ⚡ **クイック質問**：メニューバー、ホットキー、デスクトップペットから呼び出せる Siri 風のフローティング入力バー
* 🧠 **デスクトップ AI アプリに必要な機能をすべて**：ストリーミング返信、Markdown、表、コードのコピー、画像とファイル、スラッシュコマンド、モデルと思考の切り替え、権限カード
* 🗂️ **会話の管理**：プロジェクトごとのグループ化、ピン留め、名前の変更、削除、検索、新しいウィンドウで開く、チャット内検索
* 🌿 **Git パネル**：変更、差分、コミット、ブランチ、プルとプッシュ
* 🎨 **自分好みに**：12 種類の配色、フォントと行の高さ、背景画像、フル Liquid Glass またはすりガラス
* 🐾 **オプションのデスクトップペット**：AI の動きに合わせて反応します。インストール時に外すこともできます
* 🪶 **軽量**：ブラウザを内蔵せず、Rust と Flutter で作られています

> [!NOTE]
> Kumohane AI は独立したプロジェクトで、**Apple とは一切関係ありません**。「Siri AI」はビジュアルスタイルを説明するためにのみ言及しています。また、Anthropic、GitHub、Google、OpenAI とも関係ありません。各社の名称とロゴはそれぞれの所有者に帰属します。

# 目次 <!-- omit in toc -->

- [ダウンロード](#download)
- [チャットウィンドウ](#chat-window)
- [対応している AI ツール](#supported-ai-tools)
- [SSH リモート：サーバー上の AI とチャット](#ssh-remote)
- [クイック質問](#quick-ask)
- [設定](#settings)
- [デスクトップペット（オプション）](#desktop-pet)
- [筋斗雲 / Kintoun からのアップグレード](#upgrading)
- [ソースからのビルド](#building)
- [よくある質問](#faq)
- [ライセンス](#license)

<a name="download"></a>

# ダウンロード

最新バージョン：**3.0.2** · [すべてのリリース](https://github.com/Timmy5818/kumohane-ai/releases)

| お使いのコンピュータ | ファイル |
|---|---|
| Windows 10 / 11（64 ビット） | **[KumohaneAI-3.0.2-Windows-x64-Setup.exe](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Setup.exe)**（インストーラ） |
| Windows、MSI で展開 | **[KumohaneAI-3.0.2-Windows-x64.msi](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64.msi)** |
| Windows、インストール不要 | **[KumohaneAI-3.0.2-Windows-x64-Portable.zip](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Portable.zip)** |
| Apple シリコン搭載の Mac（M1 以降） | **[KumohaneAI-3.0.2-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.pkg)**<br>[KumohaneAI-3.0.2-macOS-AppleSilicon.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.dmg) |
| Intel 搭載の Mac | **[KumohaneAI-3.0.2-macOS-Intel.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.pkg)**<br>[KumohaneAI-3.0.2-macOS-Intel.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.dmg) |

macOS 11 以降が必要です。お使いの Mac がどちらかわからない場合は、アップルメニュー → このMacについて →「チップ」または「プロセッサ」を確認してください。Windows では `.exe` と `.msi` のどちらか一方だけを使ってください。両方を入れないでください。同じ場所にインストールされます。

### インストールする内容を選ぶ

インストーラでは **AI チャットウィンドウ**、**デスクトップペット**、またはその両方を選べます。どちらも後から追加・削除できます。

| インストーラ | 選び方 | 後から変更するには |
|---|---|---|
| `.exe` | 言語を選んでから、必要な機能にチェック | インストーラをもう一度実行 |
| `.msi` | 「Custom Setup」：不要な部分を「Entire feature will be unavailable」に設定（英語のみ） | 設定 → アプリ → Kumohane AI → 変更 |
| `.pkg` | 画像付きのページで必要な機能にチェック | pkg をもう一度実行 |
| `.dmg` | すべてインストール：アプリを「アプリケーション」にドラッグ | pkg を実行 |

チャットウィンドウだけをインストールした場合、メニューや設定にペット関連の項目は一切表示されません。設定のサイドバーには「デスクトップペットをインストール」という項目がひとつだけ残り、ダウンロードページにリンクしています。

<details>
<summary><b>多数の Windows パソコンにインストールする</b></summary>

```bat
start /wait KumohaneAI-3.0.2-Windows-x64-Setup.exe /S /PET=0 /UILANG=ja
msiexec /i KumohaneAI-3.0.2-Windows-x64.msi /qn ADDLOCAL=Core,Chat
```

ウインドウは表示されません。`/PET=0` でデスクトップペットを、`/CHAT=0` でチャットウィンドウを省きます。`/UILANG=` は初回起動時の言語です。終了コード 0 なら成功です。コマンドを実行したユーザーにインストールされます。
</details>

### 初回起動時の警告

このアプリは有料の開発者証明書で署名されていないため、初回はシステムから警告が表示されます。

<details>
<summary><b>Windows：「Windows によって PC が保護されました」</b></summary>

**詳細情報** → **実行** をクリックします。現在のユーザーにのみインストールされ、管理者権限は必要ありません。
</details>

<details>
<summary><b>macOS：「開けません」または「開発元が未確認」</b></summary>

1. pkg を右クリック → **開く** → もう一度 **開く**。
2. それでもブロックされる場合は、システム設定 → プライバシーとセキュリティ を開き、下にスクロールしてインストーラの項目で **このまま開く** をクリックします。

インストールしたアプリが開かない場合は、ターミナルで次を実行してください：

```bash
xattr -dr com.apple.quarantine "/Applications/Kumohane AI.app"
```
</details>

<details>
<summary><b>ダウンロードの検証</b></summary>

各リリースには、クラウドビルドで作成された `SHA256SUMS.txt` が含まれています。ファイルが本当に GitHub 上でこのソースコードからビルドされ、その後すり替えられていないことを確かめるには、[GitHub CLI](https://cli.github.com) をインストールして次を実行します：

```bash
gh attestation verify KumohaneAI-3.0.2-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai
```
</details>

<a name="chat-window"></a>

# チャットウィンドウ

<img src="docs/screenshots/ja/chat-dark.png" width="860" alt="ダークモードのチャットウィンドウ">

| 開き方 | 動作 |
|---|---|
| アプリのアイコンをクリック、または起動中にもう一度アプリを開く | チャットウィンドウを開く |
| グローバルショートカット **⌥Space**（Windows：**Alt+Space**） | どのアプリからでもチャットウィンドウを呼び出す。キーは変更可能 |
| メニューバー（タスクバー）の Kumohane AI アイコンを左クリック | 画面中央に **クイック質問** を開く |
| デスクトップペットをクリック | キャラクターの上に **クイック質問** を開く |

* **入力**：広げられる複数行の入力欄、画像とファイル（＋ ボタン、ドラッグ＆ドロップ、ペースト）、スラッシュコマンド（↑↓ で選択）、音声入力
* **返信**：ストリーミングテキスト、Markdown、表、コピーボタン付きのシンタックスハイライトされたコード、AI が使用中のツール、停止ボタン。どの返信も Markdown として **コピー**、**再生成**、**読み上げ** ができ、自分のメッセージを **編集** して再送信することもできます
* **権限**：AI がファイルを編集したりコマンドを実行したりしようとすると、カードが表示され **許可**、**拒否**、**このチャットでは許可** を選べます。Claude Code 自体の権限設定に従わせることもできます
* **会話**：プロジェクトごとにグループ化、ピン留めしたチャットは上部に表示、名前の変更、削除（確認あり）、検索、新しいウィンドウで開く、チャット内検索。チャットは最新のメッセージから開き、上にスクロールすると古いメッセージを読み込みます
* 入力欄の上の **ステータス行**：使用中のコンテキスト量、プロジェクトフォルダ、現在のモデル、このターンにかかった時間
* **プロジェクトフォルダ**：新しいチャットは前回のフォルダを使い、最近使った 5 つを記憶します
* **Git パネル**：変更されたファイル、ステージング、差分、コミット、ブランチ、プルとプッシュ（ローカルフォルダのみ）

<img src="docs/screenshots/ja/new-chat.png" width="860" alt="新しいチャットを始める：AI とプロジェクトフォルダを選ぶ">

<a name="supported-ai-tools"></a>

# 対応している AI ツール

**設定 → AI ソース** でソースの追加、名前の変更、アイコンの変更ができます。サイドバーではチャットがソースごとにまとめられます。実行中のチャット（ターミナルで実行中のものも含む）の横にはスピナーが表示されます。チャットをダブルクリックすると新しいウィンドウで開きます。

| ソース | 必要なもの | 過去のチャット | 備考 |
|---|---|:---:|---|
| Claude Code | `claude` コマンドがインストール済み | ✅ | モデル、思考の深さ、権限モードを切り替え可能 |
| GitHub Copilot | Copilot CLI がインストール済みでサインイン済み | ✅ | |
| Google Antigravity | `agy` がインストール済みでサインイン済み | ✅ | |
| **SSH リモート** | ホスト名とユーザー（SSH の設定を使用） | ✅ | Claude Code などのツールを **リモートマシン上で** 実行（[詳細](#ssh-remote)） |
| AI URL | OpenAI 互換の URL と API キー | Kumohane AI で始めたチャット | セルフホストのモデル（Ollama、LM Studio…）やその他のサービス |
| その他のコマンド | [ACP](https://agentclientprotocol.com) に対応した任意のコマンドラインツール | ツールによる | |

* **過去のチャットも表示されます。** ターミナルで行った会話が一覧に並び、開けば中断したところから続けられます。Copilot と Antigravity のチャットはツール自体から読み込みます。新しいチャットが表示されない場合は、ソースを右クリック → **再読み込み** を選んでください。
* **名前の変更は同期されます。** Kumohane AI でチャットの名前を変えると、Claude Code（SSH リモートを含む）、Copilot、Antigravity でも名前が変わります。逆にそれらのツールで `/rename` を使うと、数秒以内にこちらにも反映されます。
* **削除** すると、Antigravity と Copilot の記録はごみ箱 / ゴミ箱に移動します。
* 各ツールの **サインイン、サインアウト、インストール** は 設定 → AI ソース から行えます。本物のターミナルウィンドウが開き、ツール自身のサインイン手順を進めます。Kumohane AI がパスワードを見ることはありません。
* **API キー** はシステムのキーチェーン（Windows では資格情報マネージャー）に保存され、設定ファイルには決して書き込まれません。

<a name="ssh-remote"></a>

# SSH リモート：サーバー上の AI とチャット

VPS や開発サーバーで Claude Code を使っているなら、デスクトップから直接チャットできます。重いターミナルセッションも、サーバー上の Web UI も必要ありません。

<img src="docs/screenshots/ja/settings-ai-sources.png" width="720" alt="SSH リモートを含む AI ソース">

**設定方法**

1. まず、ターミナルから接続できることを確認します（例：`ssh dev@my-vps`）。鍵認証でのログインをおすすめします。Kumohane AI は普段の SSH 設定（`~/.ssh/config`、鍵、agent）を使い、パスワードを尋ねたり保存したりすることはありません。
2. サーバーに AI ツール（例：`claude`）をインストールし、一度サインインしておきます。
3. Kumohane AI で **設定 → AI ソース → 追加 → SSH リモート** を開きます。ホスト（`user@host`、または SSH 設定の `Host` エイリアス）を入力します。**踏み台ホスト** が必要な場合は、その欄も入力します。
4. サーバーがサイドバーに表示され、専用のチャット一覧が使えるようになります。新しいチャットでは **サーバー上の** プロジェクトフォルダを選べます。

**できること**

* AI は **サーバー上で** 動作し、ファイルも **サーバー上で** 編集します。自分で SSH 接続して `claude` を起動したのと同じです。
* そのサーバーでの過去のチャットが一覧に表示され、名前を変えたり続きを話したりできます。
* 権限カード、モデルの切り替え、添付ファイル、クイック質問は、ローカルのツールとまったく同じように使えます。
* サーバー上のツールへのサインインは 設定 → AI ソース から始められます。SSH セッション付きのターミナルが自動で開きます。
* 接続に失敗した場合は、ソースに SSH のエラーが表示されるので、何を直せばよいかがわかります。

<a name="quick-ask"></a>

# クイック質問

<img src="docs/screenshots/ja/quick-ask.png" width="520" alt="クイック質問">

メニューバー（タスクバー）のアイコンかデスクトップペットをクリックすると、Siri 風の半透明な入力バーが表示されます：

* 長い質問は自動で折り返され、5 行を超えると入力欄の中でスクロールします
* 入力欄の下の行に、質問の送り先の AI とチャットが表示されます。設定で特定の会話に固定したり、毎回選んだ AI とプロジェクトフォルダで新しいチャットを始めたりできます
* 画像やファイルを添付できます。「ペースト」はクリップボードに画像かファイルがあるときだけ表示されます
* 回答が届くと、パネルは画面の中央上部に移動します。展開ボタンをクリックすると、フルサイズのチャットウィンドウで続けられます
* 外側をクリックすると閉じます（AI が考え中のときを除く）。AI が権限を求めると、再び表示されます

<a name="settings"></a>

# 設定

すべての設定はひとつのサイドバーにまとまっています。一番上に **一般**、続いて **チャット** と **デスクトップペット** のセクション、最後に **情報** があります。

| 一般 | 外観 |
|:---:|:---:|
| <img src="docs/screenshots/ja/settings-general.png" width="420" alt="一般"> | <img src="docs/screenshots/ja/settings-appearance.png" width="420" alt="外観"> |
| ログイン時に起動、ログイン時にチャットを開く、インターフェイスのサイズ、ガラス効果、言語、全設定の書き出しと読み込み | すべてのウィンドウ共通の 12 種類の配色、チャットの幅、フォント、行の高さ、背景画像 |
| **モデルと権限** | **クイック質問** |
| <img src="docs/screenshots/ja/settings-model.png" width="420" alt="モデルと権限"> | <img src="docs/screenshots/ja/settings-quick-ask.png" width="420" alt="クイック質問の設定"> |
| デフォルトのモデル、思考の深さ、権限モード | 質問の送り先、パネルの表示位置、アニメーション |
| **ショートカットと音声** | **チャットのバックアップ** |
| <img src="docs/screenshots/ja/settings-shortcuts.png" width="420" alt="ショートカットと音声"> | <img src="docs/screenshots/ja/settings-backup.png" width="420" alt="チャットのバックアップ"> |
| チャットを開くホットキー、Enter または ⌘Enter で送信、音声入力の言語 | チャット設定をすべて書き出し・読み込み。**API キーを含めることも可能**（そのファイルは大切に保管してください） |

**ガラス効果**：*フル Liquid Glass* は Siri AI のように背後の画面を屈折させます。*すりガラス* はぼかすだけで、メモリの使用量が少なくなります。macOS ではシステム標準の不透明なコントロールに切り替わります。変更時はウィンドウを開き直す前に確認するので、生成中の回答が途中で切れることはありません。

macOS では、スイッチ、メニュー、ポップアップはシステム自身のコントロールです。Windows では同じレイアウトをアプリが描画し、タイトルバーは新しいメモ帳やエクスプローラーのスタイルになっています：

<img src="docs/screenshots/ja/windows-settings.png" width="640" alt="Windows での設定画面">

**言語**：English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, Tiếng Việt, Bahasa Indonesia, Bahasa Melayu, Filipino, ไทย, ខ្មែរ, မြန်မာ, हिन्दी, বাংলা, العربية, اردو.

<a name="desktop-pet"></a>

# デスクトップペット（オプション）

> [!TIP]
> デスクトップペットは **オプションのコンポーネント** です。インストール時に「デスクトップペット」のチェックを外せば、純粋な AI チャットアプリになります。後からインストーラをもう一度実行すれば、ペットを追加できます。

小さなキャラクターがデスクトップの隅に住み、AI の様子に合わせて動きを変えます。AI が考えたりツールを使ったりしている間は作業中、終わると喜び、誰もいないときは眠ります。

<div align="center">
<img src="packs/goku/preview/working.webp" width="200" alt="作業中"> <img src="packs/goku/preview/happy.webp" width="200" alt="喜び"> <img src="packs/goku/preview/sleeping.webp" width="200" alt="睡眠中">
</div>

| 操作 | 結果 |
|---|---|
| キャラクターを左クリック | クイック質問を開く（ペットのみの場合：セリフを話す） |
| ドラッグ | 移動する（「右端に吸着」がオンなら右端に戻る） |
| 右クリック、またはトレイアイコンをクリック | メニューを開く |

| 作業中 | 喜び | 睡眠中 | 待機中 | アイドル |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="130"> | <img src="packs/goku/preview/happy.webp" width="130"> | <img src="packs/goku/preview/sleeping.webp" width="130"> | <img src="packs/goku/preview/waiting.webp" width="130"> | <img src="packs/goku/preview/idle.webp" width="130"> |
| AI が実行中 | 通常時、または完了直後 | AI が 30 分動いていない、または 15 分操作がない | AI があなたを待っている | 手動で設定 |

これらはデフォルトの設定です。「表示するタイミング」で変更したり、独自の状態を追加したりできます。同梱のキャラクターは **悟空**（`packs/goku/`）ですが、アプリ自体は特定のキャラクターに依存していません。

設定 → AI 連携 で **AI ツールを接続** します。ペットは Claude Code、GitHub Copilot、Google Antigravity に反応し、Kumohane AI のウィンドウでのチャットにも反応します。

| ツール | 通知の追加先 | 備考 |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | アプリ、IDE、CLI。「あなたを待っている」イベントはなし |

記録されるのは「考え中」や「完了」のような単語ひとつだけです。**会話の内容が読まれることはありません。** 既存の設定はそのまま残し、変更前にバックアップします。オフにすると通知は削除されます（macOS ではアプリを削除する前にオフにしてください。Windows ではアンインストーラが自動で行います）。

**自分のキャラクターを使う**：設定 → キャラクターと状態 で、ひとつの状態を差し替えたり、フォルダや ZIP からセットごと読み込んだりできます。背景が透明なアニメーション WebP、APNG、GIF、または静止画の PNG に対応。正方形、256〜1024 px、1〜8 秒。読み込みウィンドウには、AI でアニメーションを作るための手順、プロンプト、サンプルファイルが用意されています。

### チャットウィンドウの中で

「設定 → チャットペット」をオンにすると、キャラクターがチャットウィンドウの隅に座り、AI に合わせて「作業中」「あなたの返事待ち」「完了」と変わります。専用の場所があるので会話や入力欄を隠すことはなく、新しいチャットの画面では表示されません。

<div align="center">
<img src="docs/screenshots/ja/chat-pet.png" width="860" alt="チャットウィンドウの隅のキャラクター">
</div>

### ペットのスクリーンショット

| キャラクターと状態 | 外観と位置 |
|:---:|:---:|
| <img src="docs/screenshots/ja/pet-characters.png" width="420" alt="キャラクターと状態"> | <img src="docs/screenshots/ja/pet-position.png" width="420" alt="外観と位置"> |
| **表示するタイミング** | **セリフ** |
| <img src="docs/screenshots/ja/pet-when.png" width="420" alt="表示するタイミング"> | <img src="docs/screenshots/ja/pet-lines.png" width="420" alt="セリフ"> |
| **AI 連携** | **チャットペット** |
| <img src="docs/screenshots/ja/settings-ai-connections.png" width="420" alt="AI 連携"> | <img src="docs/screenshots/ja/settings-chat-pet.png" width="420" alt="チャットペット"> |

| うれしい | 作業中 |
|:---:|:---:|
| <img src="docs/screenshots/ja/pet-happy.png" width="300" alt="うれしい"> | <img src="docs/screenshots/ja/pet-working.png" width="300" alt="作業中"> |

*吹き出しのセリフは自由に編集できます（上の画像は日本語）。付属キャラクターのセリフは日本語で、表示言語の訳が下に付きます（日本語表示のときは日本語だけ）。*

<a name="upgrading"></a>

# 筋斗雲 / Kintoun からのアップグレード

Kumohane AI は以前 **筋斗雲（Kintoun）** という名前でした。新しいバージョンを上書きインストールしてください：

* 古いアプリは自動で削除されます（Windows ではアンインストールされ、Mac では pkg が `筋斗雲.app` を削除します）。
* 設定、チャット、キャラクター、セリフは、初めて起動したときに新しいフォルダへ移行されます。
* 「ログイン時に起動」の設定は引き継がれます。
* 古いダウンロードリンクと古いリポジトリの URL は、ここにリダイレクトされます。

<a name="building"></a>

# ソースからのビルド

[Rust](https://rustup.rs) 1.92 以降と [Flutter](https://docs.flutter.dev/get-started/install) 3.50 が必要です：

```bash
git clone https://github.com/Timmy5818/kumohane-ai.git
cd kumohane-ai
(cd app && flutter build macos --release)   # on Windows: flutter build windows --release
cargo run --release
```

リリース用のインストーラは `.github/workflows/build.yml` によってクラウドでビルドされます。Windows の `.exe`（NSIS）、`.msi`（WiX 5）、ポータブル版 zip、そして Mac 用の `.dmg` と `.pkg` ファイルです。自分の Mac で pkg を作るには、`tools/setup-mac.sh`（初回のみ）を実行してから `tools/package.sh` を実行します。

<details>
<summary><b>プロジェクトの構成</b></summary>

```
src/main.rs             Main process: event loop, menus, hotkeys
src/chat/               Chat host (separate process): AI connections, history, permissions, Git, backup
  claude.rs acp.rs        Claude Code; Copilot, Antigravity and other ACP tools
  remote.rs api.rs        SSH remote; OpenAI-compatible URLs
  auth.rs launch.rs       Sign-in status, install and sign-in; starting AI tools
src/engine.rs           Which state the pet shows (pure rules)
src/sessions.rs         What each AI is doing
src/hooks.rs            Adding and removing notifications in AI tools
src/config.rs           Settings file and installed components
src/library.rs          Characters, import/export, backup
src/settings_window.rs  Settings window data (separate process)
app/lib/                Settings window UI (Flutter)
app/lib/chat/           Chat window and Quick Ask UI
app/macos/ app/windows/ Window frames (native macOS controls; Windows title bar and blur)
src/platform/           Windows- and macOS-specific code
packaging/  tools/      Installers (NSIS, WiX, pkg); logo, icons and packaging
```

ロゴは `tools/make_logo.swift` で描画され、`tools/make_icon.py` がそこからすべてのサイズのアイコンを作ります。Claude Code でこのコードを開発する場合は、[開発者ガイド](.claude/skills/kintoun-dev/SKILL.md)が自動で読み込まれます。
</details>

<a name="faq"></a>

# よくある質問

**チャットに Claude Code が見つからないと表示される。** ターミナルで `claude` が動作し、サインイン済みであることを確認してください。設定 → AI ソース にも状態が表示され、サインインボタンがあります。

**設定やチャットはどこに保存される？** Windows：`%APPDATA%\KumohaneAI`。macOS：`~/Library/Application Support/KumohaneAI`。各ツール自身の履歴（例：`~/.claude`）は元の場所に残り、Kumohane AI はそれを読み込むだけです。

**デスクトップペットを後から追加したい。** 同じバージョンのインストーラをもう一度実行し、「デスクトップペット」にチェックを入れてください（`.msi` の場合：設定 → アプリ → 変更）。チャットと設定はそのまま残ります。

**アンインストールするには？** Windows：設定 → アプリ → アンインストール。macOS：設定 → このアプリについて → **アンインストール…**。チャットと設定を残すかどうかを選べます。

**ペットが消えた。** トレイアイコン → 右下に戻す。それでも見えない場合は、レイヤーを「常に手前に表示」に設定してください。

<a name="license"></a>

# ライセンス

コード（`src/`、`app/`、`tools/`、`packaging/`）とアプリのアイコン（`assets/`）は **MIT** ライセンスです：[LICENSE](LICENSE)。

`packs/goku/` のキャラクターアニメーションは **非公式・非営利のファン作品** であり、**MIT ライセンスの対象外** です。ドラゴンボールと孫悟空はそれぞれの権利者に帰属し、本プロジェクトは鳥山明氏、バードスタジオ、集英社、東映アニメーションとは一切関係ありません。アニメーションは AI で生成されたもので、アプリとは分けて管理しています。詳しくは [NOTICE.md](NOTICE.md) をご覧ください。権利者の方でご懸念がある場合は、[issue を作成](https://github.com/Timmy5818/kumohane-ai/issues)してください。

使用しているオープンソースソフトウェア：[docs/THIRD_PARTY.md](docs/THIRD_PARTY.md)。ロードマップ：[docs/PLAN.md](docs/PLAN.md)。
