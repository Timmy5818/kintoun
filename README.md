<div align="center">

<img src="assets/icon.png" width="128" alt="筋斗雲">

# 筋斗雲

**在桌面上跟你的 AI 工具聊天：Claude Code、GitHub Copilot、Google Antigravity、SSH 遠端主機，一個視窗全部搞定。**
**想要的話，再加一個住在桌面角落、跟著 AI 一起工作的小夥伴。**

[![Release](https://img.shields.io/github/v/release/Timmy5818/kintoun?label=下載)](https://github.com/Timmy5818/kintoun/releases/latest)
![平台](https://img.shields.io/badge/平台-Windows%20x64%20%7C%20macOS%20Intel%20%7C%20macOS%20Apple%20晶片-blue)
![Rust](https://img.shields.io/badge/Rust-2024-orange)
![Flutter](https://img.shields.io/badge/畫面-Flutter-02569B)

<img src="packs/goku/preview/working.webp" width="220" alt="工作中"> <img src="packs/goku/preview/happy.webp" width="220" alt="開心"> <img src="packs/goku/preview/sleeping.webp" width="220" alt="睡著">

*A native AI chat app for Windows and macOS that talks to Claude Code, GitHub Copilot, Google Antigravity, SSH servers and OpenAI-compatible APIs, plus an optional desktop pet that reacts to what your AI is doing. Written in Rust and Flutter. Available in 21 languages.*

</div>

## 特色

**AI 聊天**

- 💬 **一個視窗接所有 AI**：Claude Code、GitHub Copilot、Google Antigravity、SSH 遠端主機上的工具、OpenAI 相容的 API 網址，都在左邊側欄切換；**以前在終端機聊的對話也會列出來**，點開就能看、接著聊
- ⚡ **快速提問**：按一下選單列（工作列）圖示或點桌面寵物，跳出像 Siri 一樣的半透明輸入框，問完就關
- 🧠 **跟桌面版 AI App 一樣好用**：逐字顯示、Markdown、表格、程式碼一鍵複製、圖片和檔案、斜線指令、換模型與思考強度、AI 要改檔案時跳出確認卡片
- 🗂️ **對話管理**：依專案分組、釘選、重新命名、刪除、搜尋、在新視窗打開、對話內搜尋
- 🌿 **Git 面板**：看變更、差異、提交、切分支、拉取與推送
- 🎨 **外觀隨你調**：12 種配色、字型與行高、背景圖、Liquid Glass 玻璃效果（macOS 用系統原生元件）

**桌面寵物（安裝時可以不裝）**

- 🤖 **跟著 AI 換動作**：AI 在想、在用工具、在等你、做完了，人物都會換動作
- 🧩 **可以換成自己的角色**：匯入動態 WebP、APNG、GIF，自己決定什麼時候出現
- ⏰ **不用 AI 也能玩**：照排程、開啟某個程式、電腦沒人用時換動作；點一下會說話

**共通**

- 🖥️ **Windows 和 macOS 都能用**，不需要另外安裝任何東西
- 🌏 **21 種介面語言**：繁體中文、简体中文、日本語、한국어、English、Español、Français、Deutsch、Português、Русский、Tiếng Việt、Bahasa Indonesia、Bahasa Melayu、Filipino、ไทย、ខ្មែរ、မြန်မာ、हिन्दी、বাংলা、العربية、اردو
- 🪶 **省資源**：沒有內嵌瀏覽器；只開聊天時桌面寵物的程式完全不跑

## 下載與安裝

目前最新版：**3.0.0**。安裝時可以**勾選要裝「AI 聊天視窗」「桌面寵物」或兩個都裝**，之後也能再加裝或移除。

| 你的電腦 | 檔案 |
|---|---|
| Windows 10／11（64 位元） | **[Kintoun-3.0.0-Windows-x64-Setup.exe](https://github.com/Timmy5818/kintoun/releases/download/v3.0.0/Kintoun-3.0.0-Windows-x64-Setup.exe)**（安裝檔，有中文、日文畫面） |
| Windows，公司電腦用 MSI 派送 | **[Kintoun-3.0.0-Windows-x64.msi](https://github.com/Timmy5818/kintoun/releases/download/v3.0.0/Kintoun-3.0.0-Windows-x64.msi)**（安裝畫面是英文） |
| Windows，不想安裝 | **[Kintoun-3.0.0-Windows-x64-Portable.zip](https://github.com/Timmy5818/kintoun/releases/download/v3.0.0/Kintoun-3.0.0-Windows-x64-Portable.zip)**（解壓縮就能用，兩個功能都有） |
| Mac，Apple 晶片（M1 之後） | **[Kintoun-3.0.0-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kintoun/releases/download/v3.0.0/Kintoun-3.0.0-macOS-AppleSilicon.pkg)** |
| Mac，Intel | **[Kintoun-3.0.0-macOS-Intel.pkg](https://github.com/Timmy5818/kintoun/releases/download/v3.0.0/Kintoun-3.0.0-macOS-Intel.pkg)** |

> Mac 不確定是哪一種？左上角蘋果選單 → 關於這台 Mac，看「晶片」或「處理器」。需要 macOS 11 以上。
> `.exe` 和 `.msi` 裝在同一個地方，選一種就好，不要兩種都裝。

### 選擇要裝什麼

| 安裝檔 | 怎麼選 | 之後想改 |
|---|---|---|
| `.exe` | 「選擇元件」那一頁勾選 | 再執行一次安裝檔 |
| `.msi` | 「Custom Setup」那一頁，不要的元件選「Entire feature will be unavailable」 | 設定 → 應用程式 → Kintoun → 修改 |
| `.pkg` | 「安裝類型」按「**自訂**」，勾選要的項目 | 再執行一次 pkg |

**只裝聊天視窗時**，選單和設定裡完全不會出現桌面寵物的東西，設定側欄只留一個「安裝桌面寵物」，按下去會打開這裡的下載頁：

<img src="docs/settings-no-pet.png" width="560" alt="沒裝桌面寵物時的設定">

### 第一次打開時的警告

程式沒有購買付費的開發者簽章，所以**第一次安裝或打開時系統會警告**：

<details>
<summary><b>Windows：「Windows 已保護您的電腦」</b></summary>

按「**其他資訊**」→「**仍要執行**」。安裝不需要系統管理員權限，只裝給目前的使用者。
</details>

<details>
<summary><b>macOS：「無法打開」或「無法驗證開發者」</b></summary>

1. 在 pkg 上按右鍵 →「**打開**」→ 再按一次「打開」
2. 還是被擋的話：到「系統設定 → 隱私權與安全性」，往下找到這個安裝檔，按「**強制打開**」

裝好之後如果程式打不開，在終端機輸入：

```bash
xattr -dr com.apple.quarantine "/Applications/筋斗雲.app"
```
</details>

<details>
<summary><b>確認下載的檔案沒有被換掉</b></summary>

想確認下載的檔案是完整的，可以比對 Release 裡的 `SHA256SUMS.txt`（由雲端打包時產生）。

要進一步確認「這個檔案真的是這份原始碼在 GitHub 上編出來的、中途沒有被換掉」，
裝了 [GitHub CLI](https://cli.github.com) 之後執行：

```bash
gh attestation verify Kintoun-3.0.0-Windows-x64-Setup.exe --repo Timmy5818/kintoun
```

雜湊檔和安裝檔放在同一個地方，所以雜湊只擋得住「下載壞掉」；上面這個指令核對的是 GitHub 簽發的建置來源證明，才擋得住「被人換掉」。
</details>

## AI 聊天

### 打開聊天

| 方式 | 效果 |
|---|---|
| 點程式圖示，或程式已經在跑時再打開一次 | 打開聊天視窗 |
| 全域快捷鍵 **⌥Space**（Windows：**Alt+Space**） | 在任何程式裡叫出聊天視窗，按鍵可以自己改 |
| 左鍵點選單列（工作列）的筋斗雲圖示 | 在螢幕中間跳出**快速提問** |
| 點桌面寵物 | 在人物頭上跳出**快速提問** |

### 可以接的 AI

在「設定 → AI 來源」新增、改名字、換圖示；左邊側欄可以收合、依來源分組；正在跑的對話右邊會轉圈圈（在終端機裡用 Claude Code、Copilot、Antigravity 時也會），連點兩下用新視窗打開。

| 來源 | 需要 | 以前的對話 | 備註 |
|---|---|:---:|---|
| Claude Code | 本機裝好 `claude` 指令 | ✅ | 可以換模型、思考強度、權限模式 |
| GitHub Copilot | 本機裝好 Copilot CLI 並登入 | ✅ | |
| Google Antigravity | 本機裝好 `agy` 並登入 | ✅ | |
| SSH 遠端 | 主機名稱、帳號（用你電腦上的 SSH 設定） | ✅ | 直接跑遠端主機上的 Claude Code 等工具，改的是遠端的檔案；不用再開終端機連進去 |
| AI 網址 | OpenAI 相容的網址與金鑰 | 只有用筋斗雲聊的 | 自己架的模型或其他服務 |
| 其他指令 | 支援 ACP 的指令版工具 | 看工具支不支援 | |

- Copilot 和 Antigravity 的舊對話是直接請工具列出來的：打開聊天視窗時讀一次；之後在終端機開的新對話，AI 回答時會自己出現，沒看到就在側欄的來源名稱上按右鍵 →「**重新整理**」。
- 這些對話存在工具自己那邊，筋斗雲不會另外存一份；釘選只在筋斗雲裡有效。
- **改名字兩邊會一起改**：在筋斗雲改，Claude Code（含 SSH 遠端）、Copilot、Antigravity 那邊也會改；在工具裡用 `/rename` 改，筋斗雲幾秒內會跟著變（SSH 遠端要按「重新整理」）。自己加的其他 ACP 工具沒有這個功能，改名只有筋斗雲看得到。
- 刪除會把 Antigravity、Copilot 那邊的紀錄移到資源回收筒（垃圾桶），那個工具裡也不會再看到；自己加的其他 ACP 工具要到那個工具裡刪。
- 各工具的**登入、登出、安裝**都在「設定 → AI 來源」，會打開真正的終端機讓你操作。
- 金鑰存在系統的鑰匙圈（Windows 認證管理員），不會寫在設定檔裡。

### 聊天視窗能做什麼

- **輸入**：多行輸入、可放大的輸入框、圖片和檔案（＋按鈕、拖放、貼上）、斜線指令（上下鍵選）、語音輸入
- **回覆**：逐字顯示、Markdown、表格、程式碼一鍵複製、看 AI 正在用什麼工具、停止產生；每則回覆可以**複製**（Markdown 格式）、**重新產生**、**朗讀**，自己的問題可以**編輯**再送
- **權限**：AI 要改檔案或執行指令時，跳出卡片讓你按「允許」「拒絕」或「這次對話都允許」；也可以改成照 Claude Code 自己的設定
- **對話**：依專案分組、釘選（同一專案的釘選排在最上面）、重新命名、刪除（會先問）、搜尋、在新視窗打開、對話內搜尋；打開對話直接顯示最新內容，往上捲才讀更早的紀錄
- **輸入框上方的狀態列**：上下文用了多少、專案位置、目前模型、本輪花費時間
- **專案位置**：新對話預設用上次的資料夾，記住最近 5 個
- **Git 面板**：變更清單、勾選、差異、提交、分支、拉取與推送（本機資料夾）

### 快速提問

點選單列圖示或桌面寵物，跳出 Siri 風格的半透明輸入框：

- 輸入框字多會自動換行，最多 5 行，再多就在框裡捲動
- 下面一行寫著「接下來跟哪段對話聊、用哪個 AI」，可以在設定裡固定成某段對話，或每次開新的對話（指定 AI 與專案位置）
- 可以放圖片、檔案；剪貼簿有圖片或檔案時才會出現「貼上」
- 回答出來後面板移到螢幕中間偏上，按右上角的放大就在完整的聊天視窗接著聊
- 點到外面就關（AI 還在想的時候不會關）；AI 要權限時會自己再跳出來

### 聊天的設定

| 外觀 | 模型與權限 | 快速提問 |
|:---:|:---:|:---:|
| <img src="docs/settings-chat-look.png" width="280" alt="外觀"> | <img src="docs/settings-chat-model.png" width="280" alt="模型與權限"> | <img src="docs/settings-quick.png" width="280" alt="快速提問"> |
| 12 種配色（聊天和設定視窗一起換）、字型、行高、內容寬度、背景圖（裁切、透明度、位置） | 預設模型、思考強度、權限模式 | 問題送去哪裡、出現的位置、動畫 |

其他還有「快捷鍵與語音」（打開聊天的按鍵、Enter 或 ⌘Enter 送出、語音輸入的語言）、「聊天備份」（全部聊天設定的匯出匯入，**包含 API 金鑰**，檔案請自己保管好）。

## 桌面寵物

### 使用方式

| 動作 | 效果 |
|---|---|
| 左鍵點人物 | 跳出快速提問（只裝桌面寵物時：說一句話） |
| 按住拖曳 | 移動位置（勾了「自動置右」時，放開會靠回右邊） |
| 右鍵點人物，或點系統圖示 | 打開選單 |

<img src="docs/windows-menu.png" width="420" alt="Windows 上的右鍵選單">

### 五種動作

| 工作中 | 開心 | 睡著 | 等待 | 閒置 |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="150"> | <img src="packs/goku/preview/happy.webp" width="150"> | <img src="packs/goku/preview/sleeping.webp" width="150"> | <img src="packs/goku/preview/waiting.webp" width="150"> | <img src="packs/goku/preview/idle.webp" width="150"> |
| AI 正在跑 | 平常、剛做完 | 30 分鐘沒用 AI，或 15 分鐘沒動電腦 | AI 等你回覆 | 手動指定 |

這是預設值，全部可以在「顯示時機」修改，也能新增自己的狀態。預設附的角色是**悟空**（`packs/goku/`），程式本身不綁定任何角色。

### 連動 AI 工具

在「設定 → AI 連動」打開要用的工具，再重新打開那個工具就會生效。用筋斗雲的聊天視窗聊天時，人物也會跟著動。

| 工具 | 通知寫在哪裡 | 注意 |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | 支援 Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | App、IDE、指令版共用；沒有「等你回覆」的通知 |

- 只會記下「思考中」「做完」這類一個單字，**不會讀取你的對話內容**
- 原本的設定都保留，修改前會備份；格式看不懂時完全不動
- 關掉就會移除。**刪除 macOS 版之前請先關掉 AI 連動**；Windows 解除安裝時會自動移除

「自訂連動」還可以用 **AI API 轉接**（把聊天軟體的 API 網址改成 `http://127.0.0.1:47821/…`，只在你的電腦裡轉送，不記錄內容和金鑰）或**執行指令**（任何程式在開始和結束時各執行一行）。

### 換成自己的角色

「設定 → 人物與狀態」可以換掉單一狀態，或用一個資料夾／ZIP 匯入整套。

| 項目 | 可以接受 | 建議 |
|---|---|---|
| 格式 | 動態 WebP、APNG、GIF、靜態 PNG | 動態 WebP |
| 背景 | 必須透明 | 透明 |
| 尺寸 | 正方形，256～1024 | 800×800 |
| 長度 | 1～8 秒，最多 120 格，每秒 8～30 格 | 3～4 秒，每秒 12～16 格 |
| 檔案大小 | 30 MB 以內 | 約 10 MB |

不符合會擋下來並說明怎麼改。匯入視窗裡有 AI 產生動畫的步驟、提示詞和範例檔。

### 桌面寵物的設定

| 人物與狀態 | 外觀與位置 |
|:---:|:---:|
| <img src="docs/settings-characters.png" width="400" alt="人物與狀態"> | <img src="docs/settings-position.png" width="400" alt="外觀與位置"> |
| 設定檔、每個狀態用哪個角色、整套匯入匯出 | 直接拖曳縮圖上的人物；大小、透明度、層級、鎖定 |
| **顯示時機** | **台詞** |
| <img src="docs/settings-when.png" width="400" alt="顯示時機"> | <img src="docs/settings-lines.png" width="400" alt="編輯台詞"> |
| 排程、開啟程式、電腦沒人用、AI 的各種動作 | Markdown、假名、字型、大小、顏色 |

## 設定視窗

全部設定在同一條側欄：最上面是兩邊共用的「一般」，接著「聊天」「桌面寵物」兩區，最後是「關於」。「聊天寵物」（在聊天視窗角落放一個跟著 AI 動的小人物）也在桌面寵物那區，桌面寵物關著時不能用。

| 一般 | AI 連動 |
|:---:|:---:|
| <img src="docs/settings-general.png" width="400" alt="一般"> | <img src="docs/settings-ai.png" width="400" alt="AI 連動"> |
| 開機啟動、開機時要不要打開聊天、介面大小、玻璃效果、語言、全部設定的匯出匯入 | 要連動哪些 AI 工具 |

macOS 上的開關、下拉選單直接用系統元件，按鈕有 Liquid Glass 的按壓動畫。Windows 上用自己畫的同一套版面，標題列是新版 Windows（像記事本、檔案總管）的樣式：

<img src="docs/windows-settings.png" width="640" alt="Windows 上的設定視窗">

## 資源用量

| | CPU（單一核心） | 記憶體 |
|---|---|---|
| 桌面寵物，Windows 11 | 約 0.5～1.2% | 私有 5～10 MB |
| 桌面寵物，macOS（Intel） | 約 2～6% | 15～30 MB |

大小 200～360、畫面縮放 100% 時的實測。人物越大、螢幕縮放越高，用量會多一些。

聊天視窗、快速提問、設定視窗都是獨立的程式，**關掉就全部歸還**。只裝聊天時，桌面寵物的程式完全不會執行。

## 自己編譯

需要 [Rust](https://rustup.rs) 1.92 以上和 [Flutter](https://docs.flutter.dev/get-started/install) 3.50：

```bash
git clone https://github.com/Timmy5818/kintoun.git
cd kintoun
(cd app && flutter build macos --release)   # Windows 改成 flutter build windows --release
cargo run --release
```

正式的安裝檔由 GitHub 雲端打包（`.github/workflows/build.yml`）：Windows 的 `.exe`（NSIS）、`.msi`（WiX 5）、免安裝版，Mac 的兩個 `.pkg`。在 Mac 上自己做 pkg：`tools/setup-mac.sh`（第一次）→ `tools/package.sh`。

<details>
<summary><b>程式架構</b></summary>

```
src/main.rs             本體：事件迴圈、選單、快捷鍵，把各部分接起來
src/chat/               聊天管家（獨立程序）：各家 AI 的連接、對話紀錄、權限、Git、備份
  claude.rs acp.rs        Claude Code；Copilot、Antigravity 等 ACP 工具（含列出它們自己的舊對話）
  remote.rs api.rs        SSH 遠端；OpenAI 相容網址
  auth.rs launch.rs       登入狀態、安裝與登入；啟動 AI 工具
src/engine.rs           桌面寵物現在該顯示哪個狀態（純規則）
src/sessions.rs         各個 AI 正在做什麼
src/hooks.rs            在 AI 工具裡加上、移除通知
src/relay.rs            AI API 轉接
src/config.rs           設定檔、檢查、安裝了哪些元件
src/library.rs          人物、整套匯入匯出、備份
src/anim.rs  clip.rs    解開動畫、檢查規格、播放
src/text.rs  canvas.rs  台詞排版、畫人物和泡泡
src/settings_window.rs  設定視窗的資料與檢查（獨立程序）
app/lib/                設定視窗的畫面（Flutter）
app/lib/chat/           聊天視窗與快速提問的畫面
app/macos/ app/windows/ 兩個平台的視窗外框（macOS 原生元件、Windows 自繪標題列與模糊玻璃）
src/platform/           Windows 與 macOS 各自的部分
packaging/  tools/      安裝檔（NSIS、WiX、pkg）；做素材、打包
```

要修改的話，請先看 [開發指南](.claude/skills/kintoun-dev/SKILL.md)，用 Claude Code 開發時會自動讀取。
</details>

## 常見問題

**聊天說找不到 Claude Code？** 先在終端機確認 `claude` 指令能用、已經登入；也可以在「設定 → AI 來源」看狀態、按登入。

**人物不見了？** 系統圖示 → 回到右下角。還是看不到，把「顯示層級」改成「最上層」。

**設定和聊天存在哪裡？** Windows：`%APPDATA%\Kintoun`；macOS：`~/Library/Application Support/Kintoun`。各工具自己的對話紀錄（例如 `~/.claude`）留在原處，筋斗雲只讀取。

**後來想加裝桌面寵物？** 下載同一版的安裝檔再執行一次，勾選「桌面寵物」（`.msi` 用「應用程式 → 修改」）。聊天紀錄和設定都會留著。

**怎麼移除？** Windows：設定 → 應用程式 → 解除安裝。macOS：先在設定裡關掉「使用 AI 連動」和「開機自動啟動」，再把程式丟到垃圾桶。

## 聲明

這是**非官方、非營利的粉絲作品**，與鳥山明、Bird Studio、集英社、東映動畫沒有任何關係，也沒有經過授權。《七龍珠》與孫悟空的權利屬於原權利人；角色動畫由 AI 產生。素材集中在 `packs/goku/`，與程式本身分開。請勿用於商業用途。權利人若有疑慮，請開 [Issue](https://github.com/Timmy5818/kintoun/issues)，會盡快處理。

本專案也與 Anthropic、OpenAI、GitHub、Google 無關，各工具的名稱與標誌屬於各公司。

## 授權

程式碼（`src/`、`app/`、`tools/`、`packaging/`）採用 **MIT**：[LICENSE](LICENSE)。

程式圖示（`assets/`）也是 MIT；`packs/goku/` 裡的角色動畫**不在 MIT 範圍內，保留一切權利**，詳見 [NOTICE.md](NOTICE.md)。

使用的開源軟體與授權：[docs/THIRD_PARTY.md](docs/THIRD_PARTY.md)。接下來的計畫：[docs/PLAN.md](docs/PLAN.md)。
