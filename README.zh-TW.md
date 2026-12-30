<div align="center">

<img src="docs/logo.png" width="128" alt="Kumohane AI">

# Kumohane AI

**一個 Siri AI 風格的視窗，集合你所有的 AI 工具。**<br>
Claude Code、GitHub Copilot、Google Antigravity、透過 SSH 連到伺服器上的 AI 工具，以及任何相容 OpenAI 的 API，全都在一個 Windows 與 macOS 原生 App 裡。

<p>
  <a href="https://github.com/Timmy5818/kumohane-ai/releases/latest"><img alt="最新版本" src="https://img.shields.io/github/v/release/Timmy5818/kumohane-ai?label=DOWNLOAD&logo=github&style=for-the-badge"></a>
  <img alt="支援平台" src="https://img.shields.io/badge/Windows%20%7C%20macOS-x64%20%26%20Apple%20silicon-0A84FF?style=for-the-badge">
  <img alt="介面語言" src="https://img.shields.io/badge/UI-21%20languages-BF5AF2?style=for-the-badge">
</p>

<p>
這份 README 也提供以下語言版本：
<a href="./README.md">🇺🇸 English</a> ·
<a href="./README.zh-CN.md">🇨🇳 简体中文</a> ·
<a href="./README.ja-JP.md">🇯🇵 日本語</a> ·
<a href="./README.ko-KR.md">🇰🇷 한국어</a> ·
<a href="./README.es-ES.md">🇪🇸 Español</a> ·
<a href="./README.fr-FR.md">🇫🇷 Français</a> ·
<a href="./README.de-DE.md">🇩🇪 Deutsch</a> ·
<a href="./README.pt-BR.md">🇧🇷 Português</a> ·
<a href="./README.ru-RU.md">🇷🇺 Русский</a>
</p>

<img src="docs/screenshots/zh/chat.png" width="860" alt="Kumohane AI 聊天視窗">

</div>

---

**Kumohane AI**（雲羽，*「雲的羽毛」*）是一款桌面 App，能連接你已經在用的 AI 工具，並把它們放進一個簡潔的介面裡，**外觀與操作感仿照 Siri AI**：半透明的 Liquid Glass 視窗、隨處都能叫出來的快速提問列，以及 macOS 原生控制項。

它不會取代你的 AI 工具，也不需要註冊新帳號。它會在這台電腦上、或**透過 SSH 在遠端機器上**執行你已經安裝好的 `claude`、`copilot` 和 `agy` 命令列工具，並顯示所有對話，包括你在終端機裡開始的那些。

* 💬 **所有 AI 集中在一個側邊欄**：Claude Code、GitHub Copilot、Google Antigravity、SSH 伺服器、相容 OpenAI 的網址
* 🌐 **SSH 遠端**：不用開終端機，就能和你 VPS 上執行的 Claude Code 聊天
* ⚡ **快速提問**：Siri 風格的浮動輸入列，可從選單列、快速鍵或桌面寵物叫出
* 🧠 **桌面 AI App 該有的都有**：串流回覆、Markdown、表格、程式碼複製、圖片與檔案、斜線指令、模型與思考切換、權限卡片
* 🗂️ **對話管理**：依專案分組、釘選、重新命名、刪除、搜尋、在新視窗開啟、在對話內搜尋
* 🌿 **Git 面板**：變更、差異比對、提交（commit）、分支、pull 與 push
* 🎨 **打造你的風格**：12 種配色、字型與行高、背景圖片、完整 Liquid Glass 或毛玻璃
* 🐾 **可選的桌面寵物**，會對 AI 正在做的事做出反應；安裝時可以不裝
* 🪶 **輕巧**：沒有內嵌瀏覽器；以 Rust 和 Flutter 撰寫

> [!NOTE]
> Kumohane AI 是獨立專案，**與 Apple 沒有任何關係**；提到「Siri AI」只是為了描述視覺風格。本專案也與 Anthropic、GitHub、Google 或 OpenAI 無關。它們的名稱與標誌屬於各自的擁有者。

# 目錄 <!-- omit in toc -->

- [下載](#download)
- [聊天視窗](#chat-window)
- [支援的 AI 工具](#supported-ai-tools)
- [SSH 遠端：和伺服器上的 AI 聊天](#ssh-remote)
- [快速提問](#quick-ask)
- [設定](#settings)
- [桌面寵物（可選）](#desktop-pet)
- [從 筋斗雲 / Kintoun 升級](#upgrading)
- [從原始碼建置](#building)
- [常見問題](#faq)
- [授權](#license)

<a name="download"></a>

# 下載

最新版本：**3.0.2** · [所有版本](https://github.com/Timmy5818/kumohane-ai/releases)

| 你的電腦 | 檔案 |
|---|---|
| Windows 10 / 11（64 位元） | **[KumohaneAI-3.0.2-Windows-x64-Setup.exe](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Setup.exe)**（安裝程式） |
| Windows，以 MSI 部署 | **[KumohaneAI-3.0.2-Windows-x64.msi](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64.msi)** |
| Windows，免安裝 | **[KumohaneAI-3.0.2-Windows-x64-Portable.zip](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Portable.zip)** |
| 搭載 Apple 晶片的 Mac（M1 及更新機型） | **[KumohaneAI-3.0.2-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.pkg)**<br>[KumohaneAI-3.0.2-macOS-AppleSilicon.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.dmg) |
| 搭載 Intel 的 Mac | **[KumohaneAI-3.0.2-macOS-Intel.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.pkg)**<br>[KumohaneAI-3.0.2-macOS-Intel.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.dmg) |

需要 macOS 11 或更新版本。不確定你的 Mac 是哪一種？蘋果選單 → 關於這台 Mac → 查看「晶片」或「處理器」。在 Windows 上 `.exe` 和 `.msi` 擇一使用即可，不要兩個都裝：它們會安裝到同一個位置。

### 選擇要安裝的項目

安裝程式可以讓你選擇 **AI 聊天視窗**、**桌面寵物**，或兩者都裝。之後隨時可以新增或移除其中一項。

| 安裝程式 | 怎麼選 | 之後要變更 |
|---|---|---|
| `.exe` | 先選語言，再勾選想要的功能 | 再執行一次安裝程式 |
| `.msi` | 「Custom Setup」：把不想要的部分設為「Entire feature will be unavailable」（只有英文介面） | 設定 → 應用程式 → Kumohane AI → 修改 |
| `.pkg` | 在有圖片的那一頁勾選想要的功能 | 再執行一次 pkg |
| `.dmg` | 全部都裝：把 App 拖到「應用程式」 | 執行 pkg |

如果只安裝聊天視窗，選單和設定裡就不會出現任何與寵物有關的內容。設定的側邊欄只會保留一個「安裝桌面寵物」項目，連回下載頁面。

<details>
<summary><b>一次裝很多台 Windows 電腦</b></summary>

```bat
start /wait KumohaneAI-3.0.2-Windows-x64-Setup.exe /S /PET=0 /UILANG=zh
msiexec /i KumohaneAI-3.0.2-Windows-x64.msi /qn ADDLOCAL=Core,Chat
```

過程不會跳出視窗。`/PET=0` 不裝桌面寵物，`/CHAT=0` 不裝聊天視窗，`/UILANG=` 指定第一次開啟時的語言。結束代碼 0 代表成功。App 會裝給執行指令的那位使用者。
</details>

### 第一次啟動時的警告

這個 App 沒有使用付費的開發者憑證簽署，所以系統第一次會跳出警告。

<details>
<summary><b>Windows：「Windows 已保護您的電腦」</b></summary>

按 **其他資訊** → **仍要執行**。它只會安裝給目前的使用者，不需要系統管理員權限。
</details>

<details>
<summary><b>macOS：「無法打開」或「來自未識別的開發者」</b></summary>

1. 在 pkg 上按右鍵 → **打開** → 再按一次 **打開**。
2. 還是被擋？系統設定 → 隱私權與安全性，往下捲到安裝程式那一項，按 **強制打開**。

如果安裝好的 App 打不開，請在終端機執行：

```bash
xattr -dr com.apple.quarantine "/Applications/Kumohane AI.app"
```
</details>

<details>
<summary><b>驗證下載的檔案</b></summary>

每個版本都附有由雲端建置產生的 `SHA256SUMS.txt`。若要確認檔案真的是在 GitHub 上由這份原始碼建置、而且之後沒被調包，請安裝 [GitHub CLI](https://cli.github.com) 並執行：

```bash
gh attestation verify KumohaneAI-3.0.2-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai
```
</details>

<a name="chat-window"></a>

# 聊天視窗

<img src="docs/screenshots/zh/chat-dark.png" width="860" alt="深色模式下的聊天視窗">

| 開啟方式 | 會發生什麼 |
|---|---|
| 點 App 圖示，或在 App 執行中再開啟一次 | 開啟聊天視窗 |
| 全域快速鍵 **⌥Space**（Windows：**Alt+Space**） | 在任何 App 中叫出聊天視窗；按鍵可以自訂 |
| 用左鍵點選單列（工作列）上的 Kumohane AI 圖示 | 在螢幕中央開啟 **快速提問** |
| 點桌面寵物 | 在角色上方開啟 **快速提問** |

* **輸入**：可展開的多行輸入框、圖片與檔案（＋ 按鈕、拖放、貼上）、斜線指令（用 ↑↓ 選擇）、語音輸入
* **回覆**：串流文字、Markdown、表格、附複製按鈕的語法上色程式碼、AI 正在使用的工具、停止按鈕。每則回覆都能以 Markdown **複製**、**重新產生**或**朗讀**，也可以**編輯**自己的訊息後重新送出
* **權限**：當 AI 想修改檔案或執行指令時，會出現一張卡片請你選擇 **允許**、**拒絕** 或 **在這個對話中允許**。你也可以改為沿用 Claude Code 本身的權限設定
* **對話**：依專案分組、釘選的對話置頂、重新命名、刪除（會先確認）、搜尋、在新視窗開啟、在對話內搜尋。對話會從最新訊息開始顯示，往上捲動時再載入較舊的訊息
* **狀態列**位於輸入框上方：顯示已使用多少上下文、專案資料夾、目前模型，以及這一輪花了多久
* **專案資料夾**：新對話會沿用上次的資料夾，並記住最近使用的五個
* **Git 面板**：已變更的檔案、暫存、差異比對、提交（commit）、分支、pull 與 push（限本機資料夾）

<img src="docs/screenshots/zh/new-chat.png" width="860" alt="開始新對話：選擇 AI 和專案資料夾">

<a name="supported-ai-tools"></a>

# 支援的 AI 工具

在 **設定 → AI 來源** 中新增來源、重新命名，或更換圖示。側邊欄會依來源分組顯示對話。正在執行的對話旁邊會出現轉圈圖示，包括在終端機裡執行的對話。雙擊對話可在新視窗中開啟。

| 來源 | 你需要 | 先前的對話 | 備註 |
|---|---|:---:|---|
| Claude Code | 已安裝 `claude` 指令 | ✅ | 可切換模型、思考強度與權限模式 |
| GitHub Copilot | 已安裝並登入 Copilot CLI | ✅ | |
| Google Antigravity | 已安裝並登入 `agy` | ✅ | |
| **SSH 遠端** | 主機名稱與使用者（使用你的 SSH 設定） | ✅ | 在**遠端機器上**執行 Claude Code 和其他工具（[詳細說明](#ssh-remote)） |
| AI 網址 | 相容 OpenAI 的網址與 API 金鑰 | 在 Kumohane AI 中開始的對話 | 自架模型（Ollama、LM Studio…）或其他服務 |
| 其他指令 | 任何支援 [ACP](https://agentclientprotocol.com) 的命令列工具 | 視工具而定 | |

* **舊對話也會出現。** 你在終端機裡進行過的對話都會列出來；打開其中一個就能從上次中斷的地方繼續。Copilot 和 Antigravity 的對話是直接從工具本身讀取；如果新對話沒出現，在來源上按右鍵 → **重新整理**。
* **重新命名會同步。** 在 Kumohane AI 中重新命名對話，Claude Code（包括 SSH 遠端）、Copilot 和 Antigravity 裡也會跟著改名；在那些工具裡用 `/rename` 改名，幾秒內也會反映到這裡。
* **刪除**時，Antigravity 和 Copilot 的紀錄會移到資源回收筒／垃圾桶。
* 每個工具都可以在 設定 → AI 來源 中**登入、登出和安裝**。系統會開啟真正的終端機視窗，讓你走工具本身的登入流程；Kumohane AI 永遠看不到你的密碼。
* **API 金鑰**存放在系統鑰匙圈（Windows 認證管理員）中，絕不會寫進設定檔。

<a name="ssh-remote"></a>

# SSH 遠端：和伺服器上的 AI 聊天

如果你在 VPS 或開發伺服器上執行 Claude Code，就能直接從桌面和它聊天。不需要開又慢的終端機連線，也不用在伺服器上架網頁介面。

<img src="docs/screenshots/zh/settings-ai-sources.png" width="720" alt="含 SSH 遠端的 AI 來源">

**設定方式**

1. 先確認你已經能從終端機連線，例如 `ssh dev@my-vps`。建議使用金鑰登入；Kumohane AI 會使用你平常的 SSH 設定（`~/.ssh/config`、金鑰、agent），絕不會詢問或儲存密碼。
2. 在伺服器上安裝 AI 工具（例如 `claude`），並登入一次。
3. 在 Kumohane AI 中開啟 **設定 → AI 來源 → 新增 → SSH 遠端**。輸入主機（`user@host`，或 SSH 設定中的 `Host` 別名）。如果需要**跳板主機**，也一併填寫該欄位。
4. 伺服器會出現在側邊欄，並有自己的對話。開新對話時可以選擇**伺服器上的**專案資料夾。

**你能得到什麼**

* AI 在**伺服器上**執行，並在**伺服器上**修改檔案，就像你自己 SSH 登入後啟動 `claude` 一樣。
* 你在那台伺服器上先前的對話都會列出來，可以重新命名並繼續聊。
* 權限卡片、模型切換、附件和快速提問，都和本機工具一樣好用。
* 可以從 設定 → AI 來源 開始登入伺服器上的工具；它會幫你開啟一個已連上 SSH 的終端機。
* 如果連線失敗，來源會顯示 SSH 錯誤訊息，讓你知道要修什麼。

<a name="quick-ask"></a>

# 快速提問

<img src="docs/screenshots/zh/quick-ask.png" width="520" alt="快速提問">

點選單列（工作列）圖示或桌面寵物，就會跳出 Siri 風格的半透明輸入列：

* 長問題會自動換行，最多五行，超過就在框內捲動
* 輸入框下方有一行字，顯示問題會送到哪個 AI、哪個對話。你可以在設定中把它固定到某個對話，或每次都用指定的 AI 和專案資料夾開新對話
* 可以附加圖片或檔案；只有剪貼簿裡有圖片或檔案時才會出現「貼上」
* 收到回答後，面板會移到螢幕中上方。按展開按鈕即可到完整的聊天視窗繼續
* 點外面會關閉它，但 AI 還在思考時不會。如果 AI 需要權限，它會再跳出來

<a name="settings"></a>

# 設定

所有設定都在同一個側邊欄：最上面是 **一般**，接著是 **聊天** 和 **桌面寵物** 兩個區塊，最後是 **關於**。

| 一般 | 外觀 |
|:---:|:---:|
| <img src="docs/screenshots/zh/settings-general.png" width="420" alt="一般"> | <img src="docs/screenshots/zh/settings-appearance.png" width="420" alt="外觀"> |
| 登入時啟動、登入時開啟聊天、介面大小、玻璃效果、語言、匯出與匯入所有設定 | 所有視窗共用的 12 種配色、聊天寬度、字型、行高、背景圖片 |
| **模型與權限** | **快速提問** |
| <img src="docs/screenshots/zh/settings-model.png" width="420" alt="模型與權限"> | <img src="docs/screenshots/zh/settings-quick-ask.png" width="420" alt="快速提問設定"> |
| 預設模型、思考強度、權限模式 | 問題要送到哪裡、面板出現的位置、動畫 |
| **快速鍵與語音** | **聊天備份** |
| <img src="docs/screenshots/zh/settings-shortcuts.png" width="420" alt="快速鍵與語音"> | <img src="docs/screenshots/zh/settings-backup.png" width="420" alt="聊天備份"> |
| 開啟聊天的快速鍵、用 Enter 或 ⌘Enter 送出、語音輸入語言 | 匯出與匯入所有聊天設定，**可選擇包含 API 金鑰**（請妥善保管那個檔案） |

**玻璃效果**：*完整 Liquid Glass* 會像 Siri AI 一樣折射背後的畫面。*毛玻璃* 只會把背後模糊化，比較省記憶體；在 macOS 上會改用系統原生的不透明控制項。變更這個設定時，會先詢問再重新開啟視窗，以免正在產生的回答被中斷。

在 macOS 上，開關、選單和彈出視窗都是系統本身的控制項。在 Windows 上則由 App 自行繪製相同的版面，標題列採用新版記事本與檔案總管的風格：

<img src="docs/screenshots/zh/windows-settings.png" width="640" alt="Windows 上的設定">

**語言**：English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, Tiếng Việt, Bahasa Indonesia, Bahasa Melayu, Filipino, ไทย, ខ្មែរ, မြန်မာ, हिन्दी, বাংলা, العربية, اردو.

<a name="desktop-pet"></a>

# 桌面寵物（可選）

> [!TIP]
> 桌面寵物是**可選元件**。安裝時取消勾選「桌面寵物」，這個 App 就是純粹的 AI 聊天 App。之後再執行一次安裝程式，就能把寵物加回來。

一個小角色住在你桌面的角落，會隨著你的 AI 改變動作：AI 在思考或使用工具時它在工作，完成時它很開心，沒人在時它就睡覺。

<div align="center">
<img src="packs/goku/preview/working.webp" width="200" alt="工作中"> <img src="packs/goku/preview/happy.webp" width="200" alt="開心"> <img src="packs/goku/preview/sleeping.webp" width="200" alt="睡覺">
</div>

| 動作 | 結果 |
|---|---|
| 用左鍵點角色 | 開啟快速提問（只裝寵物時：說一句台詞） |
| 拖曳 | 移動角色（開啟「靠右對齊」時，會回到右邊緣） |
| 按右鍵，或點系統匣圖示 | 開啟選單 |

| 工作中 | 開心 | 睡覺 | 等待中 | 待機 |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="130"> | <img src="packs/goku/preview/happy.webp" width="130"> | <img src="packs/goku/preview/sleeping.webp" width="130"> | <img src="packs/goku/preview/waiting.webp" width="130"> | <img src="packs/goku/preview/idle.webp" width="130"> |
| AI 正在執行 | 平常，或剛完成 | 30 分鐘沒有 AI，或 15 分鐘沒有操作 | AI 在等你 | 手動設定 |

以上是預設值；可以在「何時顯示」中修改，或新增自己的狀態。內建的角色是 **悟空**（`packs/goku/`）；App 本身並不綁定任何角色。

在 設定 → AI 連接 中**連接你的 AI 工具**。寵物會對 Claude Code、GitHub Copilot 和 Google Antigravity 做出反應，包括 Kumohane AI 視窗裡的對話。

| 工具 | 通知加在哪裡 | 備註 |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | App、IDE 與 CLI；沒有「在等你」事件 |

只會記錄像「思考中」或「完成」這樣的一個詞。**絕不會讀取你的對話內容。** 既有的設定會保留，並在任何變更前先備份。關閉此功能會移除通知（刪除 macOS App 前請先關閉；Windows 的解除安裝程式會自動幫你處理）。

**使用自己的角色**：在 設定 → 角色與狀態 中替換單一狀態，或從資料夾或 ZIP 匯入整組角色。支援透明背景的動態 WebP、APNG、GIF 或靜態 PNG；正方形、256–1024 px；1–8 秒。匯入視窗內附有用 AI 製作動畫的步驟、提示詞和範例檔案。

### 在聊天視窗裡

打開「設定 → 聊天寵物」，人物會坐在聊天視窗的角落，跟著 AI 變化：工作中、等你回覆、做完了。它有自己的位置，不會擋到對話和輸入框；新對話的畫面不會顯示。

<div align="center">
<img src="docs/screenshots/zh/chat-pet.png" width="860" alt="聊天視窗角落的人物">
</div>

### 寵物的截圖

| 角色與狀態 | 外觀與位置 |
|:---:|:---:|
| <img src="docs/screenshots/zh/pet-characters.png" width="420" alt="角色與狀態"> | <img src="docs/screenshots/zh/pet-position.png" width="420" alt="外觀與位置"> |
| **何時顯示** | **台詞** |
| <img src="docs/screenshots/zh/pet-when.png" width="420" alt="何時顯示"> | <img src="docs/screenshots/zh/pet-lines.png" width="420" alt="台詞"> |
| **AI 連動** | **聊天寵物** |
| <img src="docs/screenshots/zh/settings-ai-connections.png" width="420" alt="AI 連動"> | <img src="docs/screenshots/zh/settings-chat-pet.png" width="420" alt="聊天寵物"> |

| 開心 | 工作中 |
|:---:|:---:|
| <img src="docs/screenshots/zh/pet-happy.png" width="300" alt="開心"> | <img src="docs/screenshots/zh/pet-working.png" width="300" alt="工作中"> |

*泡泡裡是可以自己編輯的台詞（上圖是日文加中文）。內建人物的台詞是日文，下面加上介面語言的翻譯（介面是日文時只有日文）。*

<a name="upgrading"></a>

# 從 筋斗雲 / Kintoun 升級

Kumohane AI 以前叫做 **筋斗雲（Kintoun）**。直接把新版安裝在舊版上即可：

* 舊 App 會自動移除（Windows 會將它解除安裝；Mac 的 pkg 會刪除 `筋斗雲.app`）。
* 你的設定、對話、角色和台詞，會在第一次開啟時搬到新的資料夾。
* 「登入時啟動」會沿用。
* 舊的下載連結和舊的儲存庫網址都會重新導向到這裡。

<a name="building"></a>

# 從原始碼建置

你需要 [Rust](https://rustup.rs) 1.92+ 與 [Flutter](https://docs.flutter.dev/get-started/install) 3.50：

```bash
git clone https://github.com/Timmy5818/kumohane-ai.git
cd kumohane-ai
(cd app && flutter build macos --release)   # on Windows: flutter build windows --release
cargo run --release
```

正式版安裝程式由 `.github/workflows/build.yml` 在雲端建置：Windows 的 `.exe`（NSIS）、`.msi`（WiX 5）與免安裝 zip，以及 Mac 的 `.dmg` 與 `.pkg` 檔。若要在自己的 Mac 上製作 pkg：先執行 `tools/setup-mac.sh`（第一次），再執行 `tools/package.sh`。

<details>
<summary><b>專案結構</b></summary>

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

標誌由 `tools/make_logo.swift` 繪製；`tools/make_icon.py` 再用它產生所有尺寸的圖示。如果你用 Claude Code 開發這份程式碼，它會自動讀取[開發者指南](.claude/skills/kintoun-dev/SKILL.md)。
</details>

<a name="faq"></a>

# 常見問題

**聊天顯示找不到 Claude Code。** 請在終端機確認 `claude` 能正常執行，而且你已經登入。設定 → AI 來源 也會顯示狀態，並有登入按鈕。

**設定和對話存在哪裡？** Windows：`%APPDATA%\KumohaneAI`。macOS：`~/Library/Application Support/KumohaneAI`。各工具自己的歷史紀錄（例如 `~/.claude`）會留在原處；Kumohane AI 只會讀取。

**我想之後再加裝桌面寵物。** 再執行一次同版本的安裝程式，勾選「桌面寵物」即可（`.msi`：設定 → 應用程式 → 修改）。你的對話和設定都會保留。

**要怎麼解除安裝？** Windows：設定 → 應用程式 → 解除安裝。macOS：設定 → 關於 → **解除安裝…**，可以選擇要不要留下聊天和設定。

**寵物不見了。** 系統匣圖示 → 回到右下角。如果還是看不到，把圖層設為「永遠在最上層」。

<a name="license"></a>

# 授權

程式碼（`src/`、`app/`、`tools/`、`packaging/`）與 App 圖示（`assets/`）採用 **MIT** 授權：[LICENSE](LICENSE)。

`packs/goku/` 中的角色動畫是**非官方、非商業的同人創作**，**不在 MIT 授權範圍內**。七龍珠與孫悟空屬於其權利人所有，本專案與鳥山明、Bird Studio、集英社或東映動畫沒有任何關係。這些動畫是用 AI 產生的，並與 App 分開存放。詳見 [NOTICE.md](NOTICE.md)。權利人如有疑慮，請[開一個 issue](https://github.com/Timmy5818/kumohane-ai/issues)。

使用的開放原始碼軟體：[docs/THIRD_PARTY.md](docs/THIRD_PARTY.md)。開發藍圖：[docs/PLAN.md](docs/PLAN.md)。
