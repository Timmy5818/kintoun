---
name: kintoun-dev
description: 開發、修改、測試、打包或發布「筋斗雲」時使用（Rust＋Flutter，Windows + macOS）。包含架構、不能改壞的規則、踩過的坑、換動畫與台詞的流程、發布前檢查。改任何程式、動畫、台詞、安裝檔之前先讀。
---

# 筋斗雲開發指南

悟空本體是一個 Rust 執行檔，動畫、字型、圖示全部包在裡面。只有 `src/platform/` 分系統，其他都共用。
設定視窗的**畫面**是 Flutter（`app/`），平常不執行，打開設定時才啟動，關掉就整個結束：

```
悟空（kintoun）⇄ 管家（kintoun --settings，Rust）⇄ 畫面（KumohaneSettings／kumohane_settings.exe，Flutter）
```

兩段都用標準輸入／輸出傳一行一個 JSON。**資料、檢查、存檔、匯入匯出都在 Rust 的管家**，Flutter 只負責顯示，以及把操作（和選好的檔案路徑）傳回來。能用 Rust 做的就不要寫在 Dart。

| 檔案 | 負責什麼 |
|---|---|
| `src/main.rs` | 悟空本體：事件迴圈、滑鼠、命令列參數 |
| `src/engine.rs` | 現在該顯示哪個狀態。**純規則，有測試** |
| `src/sessions.rs` | 各 AI、各對話的狀態小檔案；`--state` 指令 |
| `src/hooks.rs` | 修改四個 AI 工具的設定檔 |
| `src/relay.rs` | AI API 轉接（只限本機） |
| `src/config.rs` | 設定的格式；讀進來一律先 `sanitize()` |
| `src/library.rs` | 人物、整套匯入匯出、`.petbackup` |
| `src/anim.rs`、`clip.rs` | 解碼與檢查動畫；縮放、壓縮暫存、播放 |
| `src/text.rs`、`canvas.rs` | 台詞排版（Markdown、假名）；畫人物與泡泡 |
| `src/layout.rs` | 位置計算。**純計算，有測試** |
| `src/link.rs` | 悟空 ↔ 設定視窗的訊息（一行一個 JSON） |
| `src/settings_window.rs` | 設定視窗的管家：打開畫面、處理畫面送來的指令、提供圖片 |
| `app/lib/` | 設定視窗的畫面（Dart）。`ui.dart` 共用元件、`pages.dart` 五個分頁、`children.dart` 台詞／顯示時機／匯入／備份 |
| `app/macos/Runner/*.swift`、`app/windows/runner/flutter_window.cpp` | 視窗本身：大小、標題、紅黃綠按鈕位置、叫到最前面（Dart 的 `goku/win`）。macOS 一個元件一個檔：`MainFlutterWindow.swift`（設定視窗）、`ChatWindow.swift`（聊天視窗與快速提問的 `ChatWindowParts`）、`ChatSidebar.swift`（系統側欄、翻譯 `L()`）、`NativeSwitch.swift`、`GlassButton.swift`、`ImpellerSwitch.swift`、`Dictation.swift`、`AppMenu.swift`、`NativePopup.swift`、`QuickScrim.swift`、`ToolbarJelly.swift`。**新增 Swift 檔要加進 `Runner.xcodeproj/project.pbxproj`**（PBXBuildFile、PBXFileReference、Runner 群組、Sources 四處） |
| `src/wallpaper.rs`、`update.rs`、`i18n.rs`、`menu.rs` | 桌布縮圖、檢查更新、選單翻譯、選單 |
| `src/platform/{mac,win}.rs` | 視窗、滑鼠、螢幕、執行中的程式。兩邊的函式必須一樣 |

新功能的規劃在 `docs/PLAN.md`，動工前先看，做完要更新狀態。

> 3.0.0 起改名 **Kumohane AI**（原「筋斗雲／Kintoun」）。看得到的名稱、程式檔名、資料夾都換了；內部記號（`KINTOUN_*` 環境變數、bundle id `io.github.timmy5818.kintoun`、鑰匙圈服務名、hooks 的 `kintoun` 名稱、`mcp__kintoun__approve`）刻意不改，避免使用者的權限和金鑰失效。LOGO：`swift tools/make_logo.swift` 畫原圖 → `tools/make_icon.py` 產生各尺寸。測試的 `config::dir()` 一律用暫存資料夾，不能碰真的設定資料夾。

## 程式的擺放原則

- 一個檔案只做一件事；Dart 的畫面大的就照功能用 `part` 拆（不改可見範圍、不動邏輯），Swift 一個類別一個檔，Rust 一個主題一個模組。
- 命名照官方慣例：Dart 類別 `UpperCamel`、其他 `lowerCamel`、只在檔內用的加 `_`；Swift 型別 `UpperCamel`、成員 `lowerCamel`；Rust 型別 `UpperCamel`、函式和模組 `snake_case`。
- 測試用的鉤子都要靠環境變數才會動，集中放（Dart 的 `chat/dev.dart`、`shot.dart`）。

## 不能改壞的規則

1. **畫質不能變差。** 動畫一律用**無損** WebP。有損就算品質 100，顏色邊緣仍然有誤差（PSNR 約 38 dB）。`tools/make_clips.py` 會逐格核對，不要拿掉。
2. **人物不能超出螢幕。** 改大小時固定的是**腳底**；曾經固定頭頂，放大就掉到螢幕下面。
3. **自動置右對齊「身體右緣」**，不是影片方框。每支動畫左右留白不同，對齊方框人會忽左忽右。
4. **透明處和影子要能點穿**。身體的判斷是透明度 > 200（`BODY_ALPHA`）；影子最深約 158。加深影子時要一起確認。
5. **不能弄壞使用者的 `~/.claude/settings.json`。** 讀不懂就停手；只動自己的項目；寫入前備份。
6. **不要把個人資料放進來**：IP、電腦名稱、使用者路徑、信箱。這是公開的儲存庫。
7. **通知不能妨礙 AI 工具。** Copilot 的 `preToolUse` 在指令失敗時會**拒絕使用工具**，所以絕對不能用；Antigravity 一定要回 `{}`，不能回 `allow`（會略過權限確認）。
8. **設定只有悟空在存檔。** 設定視窗送整份設定過來；位置（`origin`）例外，永遠以悟空手上的為準。
9. 匯入的檔案、備份、設定檔都當成不可信：先檢查尺寸再解碼、ZIP 防路徑跳脫、有一個不合格就整套不匯入。備份匯入後 AI 連動一律是關的。
10. 設定視窗關掉後不能留下任何程序：畫面關了 → 管家讀到斷線就結束；悟空關了 → 管家結束時會關掉畫面。
11. **設定視窗的外觀要和原本一樣**（`docs/settings-*.png`）。改畫面後用自動截圖逐頁比對（見下面）。

## 踩過的坑

- **模擬滾輪（CGEvent scroll）捲不動 Flutter 的設定頁**，舊版也一樣，不是程式壞了；要測捲動用 `GOKU_SHOT_SEQ=scroll:數字`。畫面上有系統的權限對話框時，點擊和滾輪會被它擋住，截圖前先看一下。

- **const widget 不會重畫**：外層 ListenableBuilder 重建時，`const` 的子 widget 會被跳過。設定頁的 `page()` 不要回傳 const；包在 const 裡的（`_Pane`、`_CornerPet`、`ChatBackdrop`）要自己 `ListenableBuilder(listenable: chat)`。只用「直接餵資料」測會漏掉（資料剛好先到）。
- **實測流程**（回報完成前必做）：`KINTOUN_CHAT_SHOT=資料夾 /Applications/Kumohane AI.app/Contents/MacOS/kumohane` 啟動真的程式（持續拍聊天畫面，只留最近 20 張）；設定視窗用選單列「前往」換頁，先 AXRaise（被蓋住的 Flutter 視窗不重畫、點不到），系統開關用 AX `click UI element`，Flutter 控制項用 CGEvent 照座標點（座標用 `GOKU_SHOT` 截圖量），再讀 settings.json 確認存了。`KINTOUN_DEBUG=1`＋debug 版 kintoun 會印出畫面收到的呼叫。測完改回使用者原本的設定。

**共通**
- 像素一律是 BGRA，而且顏色**已經乘上透明度**。縮放要在乘過之後做，不然邊緣會有黑邊。縮放後顏色不能大於透明度，否則 Windows 會出現亮點。
- 整支動畫不壓縮要一百多 MB。現在用 LZ4 壓著放，播到哪解到哪。不要改成全部攤開。
- 選單打勾項目被點時，系統會自己翻轉打勾，所以每次動作後都要 `sync_menu()`。

**Windows**
- 用 `UpdateLayeredWindow` 顯示。**不要呼叫 winit 會改視窗樣式的函式**（`set_window_level`、`set_cursor_hittest`、`set_visible`…）：winit 會整組重寫樣式，`WS_EX_LAYERED` 會不見，畫面就消失。要改就在 `win.rs` 直接呼叫系統函式。
- 座標是實際像素，縮放比例放在 `Screen::ui`；macOS 的座標是點，`ui` 固定 1、像素倍率放在 `px`。
- 寫進 Claude Code 的路徑要用 `/`，因為它用 Git Bash 執行，`\` 會被吃掉。
- 解除安裝前要先 `--remove-hooks`，不然 Claude Code 之後會一直找不到程式。

**設定視窗（Flutter）**
- 畫圖引擎看設定 `glass`（預設 `"full"`）：完整 Liquid Glass 用 **Impeller**（會折射），`"lite"` 用 **Skia**（霧面玻璃，省記憶體；聊天視窗剛打開約 52 MB，Impeller 約 121 MB）。
  - 主程式開畫面時帶 `KINTOUN_GLASS`（`Config::glass_env`）。macOS 的 release 版不吃 `FLUTTER_ENGINE_SWITCHES`，所以 `ImpellerSwitch.swift` 的 `ImpellerSwitch` 在引擎建立前把 `FLTEnableImpeller` 的讀取換成看 `KINTOUN_GLASS`；`Info.plist` 本身維持 false（沒帶環境變數時用 Skia）。Windows 的 runner 看 `GOKU_RENDER=impeller`。
  - 玻璃元件都在 `app/lib/glass.dart`，**2026-12-26 起改用 liquid_glass_widgets**（使用者決定；取代 liquid_glass_easy）。其他畫面只呼叫 `Glass`／`GlassTap`／`GlassIcon`／`GlassSwitch`／`GlassSlider`，換套件只要改這個檔案。
  - 霧面模式（`KINTOUN_GLASS=lite`）和大卡片（`lite: true`）用 `GlassQuality.minimal`（只模糊不折射）。圓角 999 的膠囊要自己夾到一半高度，套件不會夾。`main()` 在 `ensureInitialized()` 之後 `await initGlass()` 先準備特效。
  - Mac 完整模式聊天視窗多約 70 MB；Windows 上套件只用簡化版的玻璃。
  - 模擬點擊測試：新套件的按鈕在真的滑鼠點擊下正常；用 osascript 送方向鍵操作 Mac 的系統彈出選單不可靠，改用滑鼠點選單項目。
- Flutter 3.50 起 Material 元件搬到 `material_ui` 套件，`import 'package:material_ui/material_ui.dart'`，不要用 `flutter/material.dart`。
- 頁面用 `const` 建構會**不重畫**（設定變了畫面沒反應）。會讀 `model` 的元件不要加 `const`。
- 視窗被其他視窗完全蓋住時，系統會暫停重畫；自動截圖裡用 `scheduleForcedFrame()` 強迫重畫。
- 管家要等**悟空送來第一份設定**才打開畫面；畫面準備好送 `ready`，管家回 `init`（全部資料）。
- 圖片（人物、桌布）由畫面用 `asset` 向管家要，Base64 傳回來。路徑只接受 `thumb|clip/<id>/<狀態>`、`wallpaper/<n>`，有測試。
- 選檔案用 Flutter 的 `file_selector`（系統原生的選檔視窗），選好把路徑送給管家。拖放檔案用 `desktop_drop`。
- 小視窗（台詞、顯示時機、匯入、備份）蓋在設定視窗上面，後面變暗不能操作；Esc 關閉。外框照原本的獨立視窗畫：macOS 有紅黃綠、Windows 有標題列和 ✕。
- macOS 的沙盒（App Sandbox）要關掉，不然讀不到使用者選的檔案、也寫不了截圖。
- macOS 的紅黃綠按鈕位置是自己移的（`placeLights`），系統改大小、切換焦點時會重排，要再放一次。
- macOS 的桌布要「拍桌布那一層」（`wallpaper.rs`），而且要在主執行緒；管家的事件迴圈就在主執行緒跑。
- 設定畫面的圖用 `tools/make_ui_images.py` 產生的小圖，不要直接放 `packs/goku/clips` 的無損原檔，會很卡。
- Flutter 官方表示之後的版本只能在 Apple 晶片的 Mac 上打包；正式發布本來就用雲端打包，不受影響。

**macOS**
- 系統座標往上為正，程式裡往下為正，只在 `mac.rs` 換算。
- ARM 版一定要簽章（ad-hoc 就行），沒簽會直接打不開。
- 沒有「螢幕錄製」權限就截不到桌面。檢查畫面用 `--snapshot`，不需要權限。

## 聊天視窗（2.1 開發中）

```
悟空（kintoun）──開啟聊天──▶ 聊天管家（kintoun --chat，Rust，src/chat/）⇄ 畫面（同一個 Flutter 程式，KINTOUN_UI=chat）
                                 └─ 啟動 AI：claude / ssh … claude / agy acp / copilot --acp / HTTP
```

| 檔案 | 負責什麼 |
|---|---|
| `src/chat/mod.rs` | 管家：來源（Source/Backend）、目前對話、權限詢問、處理畫面的指令。指令的定義在 `cmd.rs`、剪貼簿在 `clipboard.rs`、只開一個視窗／請視窗換對話在 `launch.rs` |
| `src/chat/claude.rs` | 啟動 `claude -p --input-format/--output-format stream-json`，把輸出翻成統一事件 `Ev`（**有測試**） |
| `src/chat/history.rs` | 讀 `~/.claude/projects/*/*.jsonl`（官方說格式會變，看不懂的行一律略過） |
| `src/chat/approve.rs` | 權限詢問：`--permission-prompt-tool mcp__kintoun__approve`，MCP 伺服器就是 `kintoun --perm-mcp <port> <token>`，用本機 TCP＋通行碼問管家 |
| `src/chat/remote.rs` | SSH：`ssh host -- bash -lc '…claude…'`；遠端權限詢問用內嵌的 Python MCP＋`ssh -R` 反向通道 |
| `src/chat/acp.rs` | ACP（agy、Copilot）：JSON-RPC。`list()` 用 `session/list` 問工具自己存的對話；打開那種對話（`Cur::theirs`）時 `session/load` 的重播排成歷史（`Ev::History`）；接續我們自己存的對話時重播不顯示 |
| `src/chat/api.rs` | OpenAI 相容 `/chat/completions` 串流；金鑰在系統鑰匙圈（keyring） |
| `src/chat/store.rs` | ACP 與 API 的對話我們自己存：`<設定資料夾>/chats/<來源>/<編號>.json`；工具自己的對話清單快取在 `chat-lists/<來源>.json`（快速提問、設定視窗直接用） |
| `src/chat/git.rs` | Git 面板（只接受 status 列出的相對路徑、合法分支名） |
| `src/chat/prefs.rs` | `chat.json`：來源名稱／圖示／折疊、釘選、改名、模型等、使用者加的來源 |
| `app/lib/chat.dart` ＋ `app/lib/chat/*.dart` | 畫面（同一個 library，用 `part` 依功能拆檔）：`model.dart`（資料）、`native.dart`（`_call()`、選單列、啟動時接事件）、`actions.dart`（送出、事件、狀態列）、`app.dart`（外殼、顏色 `_C`、文字樣式）、`pane.dart`（對話區、輸入框）、`render.dart`（Markdown／訊息排版 `_Render`）、`sidebar.dart`／`top_bar.dart`（Windows 自己畫的側欄、工具列）、`git_panel.dart`、`widgets.dart`、`backdrop.dart`（背景圖、角落寵物）、`quick.dart`（快速提問）、`dev.dart`（測試鉤子）。macOS 側欄、工具列、選單、檔案選擇、朗讀在 Swift 的 `ChatWindowParts`／`ChatSidebar` |

**聊天的規則**
- **Claude Code 只能啟動使用者自己的 `claude` 指令，不用 Agent SDK、不碰登入資料**（Anthropic 條款：用 Agent SDK 做產品要改用 API 金鑰）。
- 預設不略過權限；`bypassPermissions` 不出現在畫面的選項裡。
- 對話在畫面上的編號是「來源/編號」；釘選、改名用這個當 key。改名會寫回工具（`tools::rename`、`history::rename`、`Ssh::rename`），`prefs.titles` 只在工具還沒改到或改不了時蓋過去；`titles_over` 記當時工具的名稱，工具之後又改就聽工具的（`Prefs::title`）。`Chat::sync()` 每 5 秒比對一次，有變才送 `sessions`。Claude 的名稱要看**最後一個** `custom-title`（在檔案尾巴）。刪除是移到垃圾桶；agy／Copilot 沒有刪除的 ACP 功能，直接移走它們的檔案（`tools::remove`，用筋斗雲聊的兩份都刪）。一律用 `store::to_bin`：套件預設在 macOS 會請 Finder 刪，跳出權限詢問、整個視窗卡住。
- agy／Copilot：用筋斗雲聊的，工具那邊也會有一份，`with_theirs()` 靠 `prefs.acp` 只留我們的。只是打開來看時，讀完就把工具關掉。關 ACP 工具一定要先關它的輸入（`Acp::drop`），Windows 上 npm 裝的外面包一層 cmd，只殺外層會留下孤兒。
- 用 ssh 測家裡電腦的 agy／Copilot 會顯示沒登入（碰不到系統存的密碼），要在登入的桌面環境跑（Mac 用 `launchctl bootstrap gui/…`、Windows 用互動式排程工作）。
- 長對話：管家留全部訊息，畫面一次拿 30 則（`PAGE`），清單是倒過來的（一打開就在最下面）。
- 會讀 `chat` 的 Flutter 元件不要 `const`（`_Pane`、`_Side`、`_Bar` 都踩過：資料變了畫面不動）。
- 安裝的元件：Mac `/Library/Application Support/KumohaneAI/components/{pet,chat}`、Windows `<安裝資料夾>\components\`；沒有記號＝兩個都有。開發測試用 `KINTOUN_COMPONENTS=chat|pet|both` 假裝只裝了某一個（`config::components()`）。
- 安裝檔（3.0.1 起）：
  - Windows `.exe`（`packaging/windows.nsi`）：先跳英文的選語言小視窗，再把 Flutter 畫面解到暫存資料夾執行（`app/lib/setup.dart`，用 `KINTOUN_UI=setup` 啟動），按「安裝」後它再用 `/S` 執行同一個 exe。畫面打不開會退回傳統的 NSIS 頁面。圖和文字在 `packaging/setup/`（`pic-<語言>.webp`、`texts.json`），`app/test/setup_test.dart` 檢查 21 種語言都放得下。
  - Windows `.msi`（`packaging/windows.wxs`，WiX 5）：只有英文。
  - Mac `.pkg`：圖片選擇頁是安裝程式外掛（`packaging/pane/`，由 `Pane.xib` 載入，內容用程式排），勾選結果寫在 `~/Library/Preferences/io.github.timmy5818.kumohane.setup`，由 postinstall 讀取。外掛要使用者先在系統的詢問視窗按同意才會載入。
  - Mac `.dmg`：全部都裝，App 裡有 `Contents/Resources/all` 記號，`config::components()` 看到就當兩個都裝。
  - 元件只是空的記號檔。WiX 5 的 build 不做 ICE 檢查（`-sval` 不存在，加了會失敗）；不要另外跑 `wix msi validate`，每人安裝的檔案在使用者資料夾，ICE38/64/91 一定報錯。
  - Mac 解除安裝（`src/uninstall.rs`，設定 → 關於）：先用系統密碼視窗把 App 移到垃圾桶（按取消就什麼都不動），再由主程式拿掉通知和開機啟動、結束。設定視窗用 `open-settings` 檔寫 `uninstall`／`uninstall:wipe` 通知主程式。也能用指令 `kumohane --uninstall [--wipe]`；要測就開一個磁碟映像放 App 和假的 `HOME`，不會動到真的安裝。
  - 大量安裝：`Setup.exe /S [/PET=0] [/CHAT=0] [/UILANG=ja]`；`msiexec /i … /qn ADDLOCAL=Core,Chat`。

**聊天的開發用開關**（都只影響這次執行）
- `KINTOUN_CHAT_TEST="[來源|]資料夾|訊息"`：開新對話並送出；`KINTOUN_CHAT_OPEN=來源/編號`：直接打開；`KINTOUN_CHAT_CWD=資料夾`：在那裡開新對話。
- `KINTOUN_CHAT_AUTO=allow|deny`：權限詢問自動回答（看有沒有接通）。`KINTOUN_CHAT_GIT=1`：一打開就顯示 Git 面板。
- `KINTOUN_FLUTTER_SIDEBAR=1`：在 Mac 上看 Windows 版畫面。`GOKU_WINSHOT=資料夾`：每 2 秒存視窗截圖。
- 測 SSH 不用真的主機：做一個假的 `ssh`（略過 `-o -J -R`，把 `--` 後面交給 `bash -c`）放在 PATH 最前面。
- **測完要刪掉測試留下的 Claude 對話**（`~/.claude/projects/` 裡測試資料夾那幾個），不然會出現在使用者的清單裡。

### 選單列、翻譯、匯入匯出（2026-12-26）

- **macOS 上方選單列**：Dart 組好整份（已翻譯）交給 Swift 的 `AppMenu`（`AppMenu.swift`）。聊天視窗在 `chat/native.dart` 的 `chatMenu()`，設定視窗在 `shell.dart` 的 `settingsMenu()`；共用的在 `menu.dart`。系統動作用 `role`（拷貝、最小化…），其他 id 送回 Dart；Swift 能直接做的（刪除確認、搜尋框、改標題、新增來源）在 `menuAction` 攔下。
- 管家打開畫面時給 `-AppleLanguages`（`Lang::apple()`：繁中 zh-Hant、簡中 zh-Hans、葡文 pt-BR，其他跟代碼一樣）（`Config::ui_args`），Info.plist 有 `CFBundleLocalizations`，系統自己加的項目（聽寫、全螢幕、側邊欄）才會跟著語言。`NSWindow.allowsAutomaticWindowTabbing = false`。
- **翻譯（21 種語言，2026-12-29）**：Dart 用 `tr()`，Swift 用 `L()`，Rust 選單用 `Lang::t()`，三邊讀同一份 `app/assets/i18n.json`。每列是 `中文: [ja, en, ko, cn(簡中), es, ar, th, vi, id, ms, fil, km, my(緬甸), hi, fr, bn, pt(巴西), ru, ur, de]`（順序在 `i18n.dart` 的 `langs`、Swift 的 `uiLangs`、Rust 的 `ALL`；再加語言時還要改 `langNames`、`ui.dart` 的 `fonts`、兩份 Info.plist）。`dict` 給畫面、`menu` 給 Rust 選單（同一句在選單和畫面意思不同時放 menu，例如「結束」= Quit）、`rules` 是 `[正規式, 20 個樣板]`。某語言沒翻的先用英文。字典一行一條（別用 indent 重排整份）。
  - 跟隨系統：`Lang::from_system` 認 zh-Hant/zh-HK/zh-TW→繁中、zh-Hans/zh-CN/zh-SG→簡中、其他看「-」前面的代碼（fil 是三個字母）；認不得的用英文。
  - 阿拉伯文、烏爾都文是從右到左：兩個 MaterialApp 的 builder 都包了 `Directionality(rtl)`；新寫的版面用 `EdgeInsetsDirectional`／`AlignmentDirectional`。
  - **有一條 rule 會把「A；B」拆成兩半各自翻**：句子裡有全形分號時，兩半都要在 dict 裡，不然會顯示中文。
  - 檢查漏翻：抽出所有含中文的字串跟 dict／rules 比（做法見 git 紀錄 2026-12-27 的 miss.py 思路）；大量翻譯可以交給幫手（每種語言一個），回來後檢查 key 數、$N 佔位、沒有殘留中文。
- **聊天匯入匯出**：`src/chat/backup.rs`，zip（`.chatbackup`）＝ `chat-backup.json`（chat.json＋聊天相關設定＋勾選時的 API 金鑰明碼）＋`icons/`＋`chats/`。實測：`KINTOUN_DIR=暫存 cargo test --release backup -- --ignored --test-threads=1`（會碰鑰匙圈，測完自己刪）。
- **背景圖與角落寵物**：設定存在 `chat_bg*`、`chat_pet*`、`chat_mini_w/h`；背景圖複製到設定資料夾 `chat-bg/`（sanitize 只接受這裡的檔案）。聊天畫面的底色和背景都在 `ChatBackdrop`（`_mainView` 是透明的，別再加底色蓋住背景）。角落寵物用 `petClip` 跟管家要該狀態的動畫檔（存到 `chat-pet/`）。
- **沒裝桌面寵物（使用者 2026-12-29 定案）**：設定裡完全不出現它的頁面（AI 連動、人物與狀態、外觀與位置、聊天寵物），側欄「桌面寵物」底下只留「安裝桌面寵物」（`p_get`，`PetGetPage`，按鈕到 GitHub Releases 下載）；`shell.go()` 會把桌面寵物的頁面改導到 `p_get`。快速提問頁不顯示人物和「出現的位置」，一般頁不顯示假名和人物相關說明。聊天視窗角落的人物由管家擋（`components().0 && chat_pet`）。沒裝聊天時，聊天那區仍是反白＋要安裝的提示。
- **聊天寵物屬於桌面寵物區（使用者 2026-12-29 定案）**：`c_pet` 在 `petNav`，桌面寵物關著（`pet=false`）時跟其他頁一樣反灰，聊天視窗角落的人物也不顯示（`ui_config()` 的 `pet`）。
- **回答到一半換設定**：一律走 `new_opts()`（聊天視窗的選單和設定視窗都是），不要直接 `stop()`：畫面收不到「done」會一直轉。權限用 `control_request`／`set_permission_mode` 馬上送給 Claude Code，其他的等這次答完再重開（`Cur::stale`）。
- **也開在命令列**：管家送 `open`（鍵的清單），`_alsoOpen()` 顯示紅字。Claude Code 看 `~/.claude/sessions/*.json` 的 `entrypoint`（我們啟動的是 `sdk-cli`，不算）；Copilot 看有幾個活著的 `inuse.*.lock`；agy 看 `presence/*.lock` 有沒有鎖著。後兩個分不出是不是我們自己開的，規則在 `running::elsewhere()`。
- **上下文上限**：Claude Code 每次答完的 `modelUsage.<模型>.contextWindow`，記在 `chat.json` 的 `windows`；還不知道就不顯示比例，不要猜。
- **側欄轉圈圈**：`src/chat/running.rs` 每秒看一次，有變才送 `running`（鍵的清單）。來源：每個聊天視窗自己寫的 `running/<行程>`；`~/.claude/sessions/*.json` 裡 `status=="busy"` 的（終端機的 Claude Code；`shell`＝只剩背景指令，不算）；`src/chat/tools.rs` 看 agy（`conversation_summaries.db` 的狀態＋`presence/<編號>.lock` 真的鎖著）和 Copilot（`inuse.<行程>.lock`＋`events.jsonl` 最後一個記號）。清單上沒有的會重新問一次工具。SQLite 用系統內建的，沒有多帶套件。都會檢查行程還在不在。側欄和聊天內容最下面（「思考中…」）都用 `_Dots`（`_SiriPaint`）：照 Siri 回答前的轉圈逐格量出來的（6 顆、變大變亮的位置 1.2 秒跑一圈、整圈 8 秒；使用者 2026-12-29 定案），顏色用 `_C.spin` 跟著佈景主題（比文字再深／再亮一點，淡色主題才看得清楚）。快速提問展開後的面板裡也是這個；**只有剛問完的小膠囊**維持會散開的 `_DotsPaint`。自己計時每秒 30 格、全部共用一個計時（AnimationController 會一直佔 95% 的一顆核心）；macOS 原生側欄是 `DotsView`，算法一樣。
- **側欄連點兩下＝新視窗**：點一下會等 0.3 秒才換對話，因為換對話會停掉正在跑的回答；Windows、macOS 都一樣。右上角沒有「⋯」選單時（剛打開、新對話）換成「設定」按鈕。
- **開關、拉條的玻璃用 `standard`（`glass.dart` 的 `_lens`）**：套件預設的 premium 在 Windows 第一次按要準備 10 秒多，整個設定視窗卡住。
- 開發截圖：`KINTOUN_CHAT_SHOT=資料夾` 每 3 秒存聊天畫面（Flutter 畫的部分，不含系統側欄）。

### 快速提問（點桌面寵物，像 Siri；2026-12-27）

- `kintoun --chat quick`：另一個聊天管家（單一視窗用 `quick.port`），畫面 `KINTOUN_UI=quick` → `chat/quick.dart`（`part of '../chat.dart'`，共用排版 mixin `_Render`）。一開始是輸入框＋提示卡，送出後變成回答面板；左上關閉（`exit(0)`）、右上放大（`Cmd::Expand`：連 `chat.port` 送 `kintoun-open <來源/編號>`，沒開就用 `KINTOUN_CHAT_OPEN` 開一個；AI 還在回答就先 `hide`，回答完才結束）。
- 點人物：有裝聊天就**一律**開快速提問（舊的說話泡泡和「點人物打開聊天」開關已拿掉）。寵物用 `KINTOUN_QUICK_AT="中線,頭頂,腳底"`（左上原點；mac 是點、Windows 是像素）或 `center` 告訴視窗放哪：預設放頭頂上方，上面放不下回答面板（600）才放腳底。
- 送去哪：設定 `quick_target`（new／session）、`quick_session`、`quick_source`、`quick_cwd`；另有 `quick_place`（pet／center）、`quick_autoclose`、`quick_anim`（經 `ui_config()` 傳給畫面）。設定頁是聊天區的「快速提問」分頁（`ChatQuickPage`，沒裝桌面寵物反白），清單由管家的 `quick_list` 給。
- 動畫照 Siri：彈出（縮放 0.86→1＋淡入，`Cubic(.2,1.28,.38,1)` 尾巴稍微超過）→ 送出後縮成「思考中」小膠囊（轉圈的 8 個點）→ 有回答就從膠囊長成直立面板（440×600），內容等玻璃長到一半才淡入。玻璃顏色是 Flutter 畫的上深下淺漸層＋下緣較亮的邊。
- 點到外面：mac 監聽 `didResignKey`、Windows 是 `WM_ACTIVATE` 的 WA_INACTIVE，都叫 Dart 的 `blur`；選檔時（`_picking`）和剛打開 0.8 秒內不算。點到畫布透明處也算外面。關掉時 AI 還在回答就送 `dismiss`：管家先藏視窗、回答完安靜結束（`quiet`，不打開聊天視窗）。
- **快速提問（2026-12-27 版）**：卡片上面一行是接下來跟哪段對話聊，下面四個動作（圖片 ⌘1、檔案 ⌘2、貼上剪貼簿 ⌘3、在聊天視窗打開 ⌘4；Windows 是 Ctrl）。⌘V 先叫管家 `clip`（Rust 用 arboard 讀剪貼簿：檔案清單→圖片存成暫存 PNG），回 `clipFiles`；空的才照一般文字貼上。第一次有回答時搬到螢幕中間偏上（mac `quickScreen` 動畫移視窗、Windows `fit` 帶 `screen`）。
- **點快速提問外面不能點到桌面**（macOS 點桌面會把所有視窗推開）：mac 在下面鋪一層透明接點擊視窗（`scrim`，每個螢幕一個、`canBecomeKey=false`、層級 floating−1），點到就送 `outside`。失去焦點時要等一下看焦點去哪：被自己的提示框／選檔視窗拿走不算（麥克風的「沒有麥克風」提示就是這樣把視窗關掉的）；Windows 看 `WM_ACTIVATE` 的 lParam 是不是自己的程序。Dart 按麥克風、選檔時用 `_hold()` 暫停自動關閉。
- **Windows 的標題列是自己畫的**（設定、聊天視窗；快速提問沒有標題列）：runner 的 `SetupFrame` 用 `WM_NCCALCSIZE` 拿掉系統標題列、留左右下的縮放邊，`WM_NCHITTEST` 讓最上面幾像素變成 `HTTOP`（Flutter 畫面那幾像素用子類別回 `HTTRANSPARENT`）。Dart 的 `win_frame.dart`：`WinDrag`（空白處拖動、按兩下放大，拖動層放在內容下面）、`WinCaption`（最小化／最大化／關閉，Segoe Fluent Icons 字型）。`maxState` 由 `WM_SIZE` 送來。
- **設定視窗只有一條側欄**：最上面「一般」（開機、語言、介面大小、全部設定的匯出匯入，兩邊共用），接著「聊天」「桌面寵物」兩區，最後「關於」。沒裝的那區反白，點進去只顯示要安裝的提示（`Side.missingFor`）。`goArea('chat'|'pet')` 只是跳到那區的第一頁。
- **快速提問裡的按鈕**：拖動視窗只在玻璃空白處（拖動層在內容下面），不然滑鼠按下晃 2 像素就變成拖視窗、按鈕按不下去。收起來之後 AI 才要問權限時，管家送 `reshow` 把視窗叫回來（不然 AI 一直等、程式結束不了）。
- **macOS 聊天視窗、快速提問的畫面時間會卡住**：引擎給的每一格時間都一樣（一秒還會跑 300～400 格），所有 AnimationController／Ticker 都停在第一格（玻璃按鈕按住沒反應就是這樣）。設定視窗正常，原因沒找到（不是分割視窗、也不是太早顯示視窗）。解法是 `clock.dart` 的 `ClockBinding`：每一格改用自己的碼錶當時間、重畫限制每秒 120 格；`main()` 一開始用它取代 `WidgetsFlutterBinding.ensureInitialized()`。量法：`KINTOUN_TICK_LOG=檔案`（8 秒後量 1 秒，寫 ticks 和經過時間）；`KINTOUN_PRESS_AT=x,y[,拖動距離]` 模擬按住（`KINTOUN_PRESS_LOG` 記下打到哪個元件）。
- **macOS 的下拉選單都是系統原生的**：`showGlassMenu` 在 macOS 上改叫原生 `popup`（`NativePopup`，打勾的那項對齊按鈕）；設定視窗走 `goku/win`、聊天視窗走 `goku/chat`（`nativeMenuChannel`）。有自己畫的內容（例如顏色格子）才用玻璃選單。
- **macOS 26 的系統 Liquid Glass 沒有按住的果凍效果**（27 才有），按鈕一律用 liquid_glass_widgets 的 `GlassButton`／`GlassIconButton`（`GlassTap` 在完整玻璃模式下就是 `GlassButton.custom`）。
- **選單列（通知區域）圖示**是 `assets/tray.png`（App 圖示縮成 64）。有裝聊天時左鍵叫出快速提問（`KINTOUN_QUICK_AT=center`，放在螢幕中間），右鍵才是選單。
- **台詞泡泡**（Rust `canvas.rs` 的 `bubble`）是深色半透明玻璃＋陰影＋尾巴，前 0.42 秒彈出；字色太暗（預設黑字）會自動改白字。`KINTOUN_BUBBLE_AGE=秒 kintoun --snapshot 檔 idle 0 260 台詞` 可以離線看某一格。
- **mac 的快速提問視窗大小固定 720×720**（四邊留 50 給 Flutter 畫的陰影；陰影的模糊會擴到約 3 倍 sigma，**超出畫布會被切成一條硬邊**，改陰影時要算：往下移＋3×sigma ≤ 50，現在是 8＋36），玻璃（macOS 26 用系統的 `NSGlassEffectView` Liquid Glass、tint 黑 18%；舊系統或 `KINTOUN_QUICK_BLUR` 用 `NSVisualEffectView`）每一格照 Dart 的 `shape` 移動（`[x,y,w,h,圓角,透明度]`，`final` 時才重算影子）。兩個大坑：①**整個透明的視窗系統會當成被蓋住，Flutter 不畫任何東西**→ 視窗底色要用 `alpha 0.004` 的黑色。②**這個視窗裡 Flutter 的 Ticker 時間不會往前走**（AnimationController 一直停在 0），動畫改用自己的 `Stopwatch`＋`Timer.periodic` 去設 `_ctl.value`。
- 實測：`KINTOUN_QUICK_AT=… KINTOUN_QUICK_ASK=問題 kintoun --chat quick` 自動送出；`ffmpeg -f avfoundation -pixel_format nv12 -i "0:none"` 錄螢幕看動畫（要先有螢幕錄製權限）。使用者同時在用電腦時，他的點擊會觸發「點到外面就關閉」，測試前先暫時關掉這個設定。
- **macOS 半透明視窗的坑**：模糊是系統的 `NSVisualEffectView`（hudWindow、深色外觀），放在視窗內容的後面一層，形狀由 Dart 的 `shape` 給（左上原點，Swift 要換成左下）。**Flutter 一定要放在 `NSSplitViewController` 裡**：直接當 contentViewController 或自己包一層 View 的話，這個透明視窗裡 Flutter 完全收不到點擊（打字可以）；分割視窗的項目要設 `minimumThickness`，不然改大小時被擠成 0、Impeller 會當掉。`isMovableByWindowBackground` 不能開（透明的 Flutter 會讓每次點擊都變成拖視窗），改由 Dart 在空白處 `drag`。視窗要 `isRestorable = false`，不然下次打開的聊天視窗會被套用這個小視窗的位置和大小。
- **Windows**：`flutter_window.cpp` 的 `SetupQuick()`：WS_POPUP、完全透明（`DwmEnableBlurBehindWindow` 給空範圍）、最上層、不出現在工作列。模糊在正後面另一個視窗（`glass_blur.cpp`，Windows.UI.Composition 的 `HostBackdropBrush`，每塊玻璃一個圓角），位置由 Dart 的 `shape` 每格送來。**不要改回 `DWMWA_SYSTEMBACKDROP_TYPE` 或 `SetWindowCompositionAttribute`**：它們一定鋪滿整個長方形，圓角外和兩塊玻璃中間都會霧霧的，`SetWindowRgn` 也切不掉。視窗比玻璃四周多 `_pad`（50）放影子，`Fit` 算位置時會扣掉。`glass_blur.cpp` 用 C++/WinRT，所以 Windows 的程式用 **C++20** 編譯（`runner/CMakeLists.txt`）：用 C++17 的話，雲端打包的新版 Visual Studio 會因為舊的 `<experimental/coroutine>` 直接編譯失敗（STL1011），舊版 Visual Studio 卻不會報錯，所以本機編得過不代表雲端也過。

### 文字外觀（像 Tabby）與分段按鈕（2026-12-27）

- 聊天文字設定：配色方案（`schemes.dart`，選了就照方案的深淺）、粗細／粗體粗細、連字（`FontFeature.disable('liga'/'calt')`）、備用字體、程式碼大小、內容寬度、段落間距、行高、字距。全都經過 `_s()`／`_m()`／`_w()`，匯出入在 `backup.rs` 用 Option（舊備份沒有就保留現在的值）。
- **配色是全域的（使用者 2026-12-29）**：「外觀」排在「一般」下面，`chat_scheme`／`chat_theme` 同時決定聊天和設定視窗。顏色一律走 `Pal.pick`（`ui.dart`），選了方案就從方案的背景和文字色調出來；新畫面用 `p.xxx`，不要寫死灰色。快速提問固定深色玻璃，不跟著換。
- **Windows 視窗的圓角自己切**：系統只給約 8，側欄圓角 16＋邊距 8，外圈要 24 才平行，所以用 `WinRound`（`win_frame.dart`）切，視窗本身透明（`flutter_window.cpp` 的 `Transparent`）。放到最大、貼齊並排時改直角（`square`）。底色不能放在 `WinRound` 外面，不然角落會露出來。
- 設定頁的預覽用聊天真正的排版（`ChatPreview`，`syncChatLook()` 把設定抄進 `chat`，`chat.previewDark` 讓預覽的深淺跟聊天一樣）。預覽 widget 不能 const。
- `Seg` 是 StatefulWidget：選到的玻璃膠囊會滑過去、滑過有底色、按住變深；`on` 是 null 的按鈕組按下會閃一下。`Tap` 按住會變淡。設定頁換頁淡入。

## 常做的事

**改內建台詞**：改 `src/lines.rs`（日文 `JA` ＋ 21 種語言的翻譯 `TR`，順序跟 `Lang` 一樣，日文那格空著）→ `tools/make_font.py <NotoSansJP[wght].ttf> <NotoSansTC[wght].ttf>`（只有日文或繁中變了才要）→ `cargo test`。內嵌的字型只是系統缺字時的備用。
- 台詞＝日文一行＋介面語言一行（日文介面只有日文）。`Config::sanitize` 會呼叫 `lines::localize`：跟任何一種語言的內建台詞完全一樣的才換，使用者改過的不動；所以換語言、舊版的繁中台詞都會自動跟著換。`Profile::default()` 用系統語言。
- 泡泡換行：有空白的語言（拉丁、西里爾、韓文…）整個詞一起換行（`Unit.word`、`in_word`），整行都是同一個詞才從中間斷；中日文、泰文照舊每個字都能斷。À–ÿ 和西里爾、希臘字母先用西文字型（中文字型裡是全形）。
- 用 `--snapshot` 看泡泡前一定要先 `cargo build --release`：`cargo test`／`clippy` 不會更新 `target/release/kumohane`，會拿舊版畫圖。

**換動畫**：準備 800×800、透明背景、頭尾相接的 `goku-<狀態>.mov` → `tools/make_clips.py <資料夾>`（無損壓縮，一支約 5 分鐘）→ 圖示要更新就跑 `tools/make_icon.py` → `cargo test`。
速度寫在 `make_clips.py` 的 `FPS`。五支動畫要同一套衣服、腳踩同一條線（底部往上 42 px）。

**改設定視窗的文字**：畫面寫中文原文，用 `t('中文')` 或 `tr('中文')`；翻譯放 `app/assets/i18n.json`（`dict` 是中文 →［日文, 英文］，有數字或名稱的放 `rules`）。日文、英文都要補；漏掉的會記在 `missing`。使用者自己取的名字**不要**經過 `tr()`。
`app/lib/children.dart` 的 Markdown 規則（`inline`、`badLine`）要和 `src/text.rs` 一致。

**改設定畫面後**：`cd app && ../.tools/flutter/bin/flutter analyze`，再做一次 `flutter build macos --release`（開發時管家會自動用 `app/build` 裡的）。

**自動截圖比對**：
```bash
GOKU_SHOT=<資料夾> GOKU_SHOT_SEQ=misc,ai,who,who:working,look,about,child:lines:idle,child:when:idle,child:import:pack,child:transfer:export \
  KINTOUN_DIR=<測試設定資料夾> target/release/kumohane --settings-alone
```
每一頁存成一張圖（不含系統的紅黃綠按鈕），拿去和 `docs/settings-*.png` 並排比對。
`scroll:像素` 可以把目前頁面捲下去。這種截圖只有 Flutter 畫的部分，**macOS 的開關是系統元件，不會出現在圖裡**；要看整個視窗（含開關）另外加 `GOKU_WINSHOT=<資料夾>`，每 2 秒存一張真正的視窗畫面。再加 `GOKU_PRESSTEST=1` 會在 5 秒後對第 2 個開關按住、拖過去拖回來再放開，每 40ms 存一張，用來檢查開關動畫。

**維護原則（使用者決定）：macOS 能用系統原生元件就用原生；Windows 用自己畫的（照 1.1.0 的開關／拉條／版面樣式）。** 改外觀時兩邊分開處理，不要為了統一把 macOS 改回自己畫。

**macOS 的開關是系統真正的 NSSwitch**（`NativeSwitch.swift` 的 `NativeSwitchView`，Dart 端 `ui.dart` 的 `_MacSw` 用 `AppKitView` 放進來）。自己畫怎麼調都不像（按住變玻璃、拖曳、果凍感），所以不要改回自己畫。Windows 的開關還是 Flutter 畫的。

**單獨開設定視窗**（不用悟空，直接讀寫設定檔）：`kintoun --settings-alone [頁面|lines:狀態|when:狀態|import:pack|transfer:export]`；頁面是側欄的代號（`misc`、`c_look`、`c_sources`、`ai`、`who`、`look`、`c_pet`、`about`…），直接打開那一頁。

**README 截圖（每種語言一套）**：英文放 `docs/screenshots/`，其他語言放 `docs/screenshots/<語言代碼>/`（zh cn ja ko es fr de pt ru，和設定的 `lang` 一樣），README 翻譯版指向自己那一套。示範對話也要換成該語言。不用模擬滑鼠的開發開關：`KINTOUN_CHAT_NEW=1`（打開就是選 AI 的畫面）、`KINTOUN_CHAT_SCROLL=像素`（打開對話後從最下面往上捲）、`KINTOUN_QUICK_DRAFT=文字`（快速提問先填好字、不送出）。
- Windows 設定截圖：使用者用遠端桌面、視窗縮小時整個螢幕截出來是白的，改用 `GOKU_SHOT=資料夾 GOKU_SHOT_SEQ=misc KINTOUN_DIR=暫存 kumohane.exe --settings-alone`（Windows 的標題列也是 Flutter 畫的，存出來的圖就是完整視窗）。
- 泡泡字型：西里爾、希臘、擴充拉丁字母（U+0100–052F、1E00–1EFF）先用 Helvetica／Segoe UI（`files::western`），中文字型裡這些字是全形，俄文會一個字一格。
**README 截圖**：假資料放 `/Users/Shared/Demo`（`HOME`、`KINTOUN_DIR` 指過去，`lang=en`），用 `screencapture -o -l<視窗編號>` 只拍視窗。`KINTOUN_WALLPAPER=off` 讓「外觀與位置」的預覽不拍自己的桌面。台詞泡泡用 `kumohane --snapshot 檔.webp 狀態 格數 大小 "台詞"` 離線畫，不用動桌面。

**看畫面**：
```bash
cargo run --release -- --snapshot out.webp happy 17 280 '{悟空|ごくう}！'   # 檔名 狀態 第幾格 大小 [台詞]
```

**不影響自己設定的測試**：設 `KINTOUN_DIR=<暫存資料夾>` 再執行，設定、狀態檔、防重複開啟的鎖都會改放那裡。
測連動時用假的家目錄，不要動到真的設定：`HOME=<暫存資料夾> kintoun`（Windows 不吃 `HOME`，請靠單元測試）。`--remove-hooks` 會移除全部通知。
模擬 AI：`echo '{"session_id":"x"}' | kintoun --state think --from claude`（`think`、`tool`、`ask`、`done`、`end`）。

**實機測試 Windows**：從 SSH 開的程式看不到桌面，要用工作排程（`schtasks /IT`）在登入中的桌面執行測試腳本，才能截圖和模擬滑鼠。測完刪掉排程與暫存檔。從排程點擊時 Windows 常不讓被點的視窗變成作用中（`GetForegroundWindow` 不是它），**模擬的鍵盤（Ctrl+V、打字）送不進去**，要測輸入改用 `KINTOUN_QUICK_ASK` 或點畫面上的按鈕；**不要用 Win+D**（會把使用者的視窗翻來翻去，還可能讓按鍵打進別的程式）。使用者的終端機視窗可能設成永遠在最上層，測試視窗先 `MoveWindow` 移到它蓋不到的地方再點。PowerShell 的變數名稱不分大小寫（`$W` 會蓋掉 `$w`）；`[pscustomobject]` 沒有 `.Count`，要包 `@()`。安裝檔是 NSIS，靜音安裝用 `/S`（不是 `/VERYSILENT`，用錯會停在選元件那頁等人按）。排程跑 PowerShell 時預設終端機是 Windows Terminal，`-WindowStyle Hidden` 藏不住，會在使用者桌面跳出視窗，要用 `conhost.exe --headless powershell …` 包起來。
- 好用的做法：用 `schtasks /IT` 在桌面上跑一個常駐的 PowerShell 小助手，它一直看某個資料夾有沒有 `cmd.ps1`，有就執行並把結果寫回 `out.txt`；Mac 這邊用 ssh/scp 丟指令、拿截圖。就能像 Mac 一樣一步一步點、打字、截圖（`CopyFromScreen`）。
- PowerShell 函式不要取名 `Move`（是 `Move-Item` 的別名，別名優先，會去搬檔案）。
- 模擬按鍵要用 `keybd_event` 並帶**掃描碼**（`MapVirtualKey`）：`SendKeys` 的 Ctrl+V、Ctrl+A 送不到 Flutter；方向鍵等要加「延伸鍵」旗標（1），否則會被當成數字鍵盤。
- 使用者的 Windows 預設是注音輸入法，直接打英文會變成注音，要用剪貼簿＋Ctrl+V 貼上。
- 縮圖拖不動先看 `locked`（鎖定位置）是不是開著。
- **聊天視窗裡的 Flutter 動畫（route 的淡入、AnimatedContainer）在 macOS 上有時會卡在第一格**：選單、對話框不要用淡入動畫（`Duration.zero`），否則會整個透明看不到但還擋著滑鼠。
- 選單和對話框一律用 `glass_menu.dart` 的 `showGlassMenu`／`showGlassDialog`（半透明、跟 macOS 選單一樣），不要用 Material 的 `showMenu`／`AlertDialog`。有自動測試 `app/test/glass_menu_test.dart`。
- Windows 的聊天工具列（`_Bar`）要跟 macOS 的 NSToolbar 保持一樣：標題置中、對話內搜尋、「⋯」選單。改 macOS 的工具列時，Windows 也要一起改。側欄（`_Side`）也照 macOS：浮起來的圓角面板、「收合側欄／新增來源」在側欄右上（收起來時移到工具列）、「新對話」在工具列最左邊、選到的對話是淡灰底藍字、對話之間有分隔線。兩邊按鈕共用同一條中線（`_barH`）。
- 大面積的玻璃卡片用 `lite: true`（不折射），折射在大塊白底上會出現深淺不一的色帶。
- `LiquidGlassSwitch` 要用 `layout: LiquidGlassSwitchLayout().scaled(…)` 等比例縮放；只給 width/height 圓鈕不會跟著縮。

## AI 帳號（設定 → 聊天 → AI 來源）

- `src/chat/auth.rs`：查狀態用各工具自己的指令（`claude auth status --json`、`agy login --status`；Copilot 沒有查狀態的指令，看環境變數、`~/.copilot/config.json`、鑰匙圈、`gh auth status`）。登入、安裝打開真正的終端機（macOS `.command`、Windows `.cmd`），跑完把結束代碼寫進 `.done` 檔，設定頁自動更新或顯示失敗。登出直接在背景跑。
- Windows 的 `.cmd` 裡呼叫工具要用 `call`（npm 裝的是 `.cmd`，不加 call 不會回來）；寫結束代碼要寫成 `>"檔案" echo %errorlevel%`（`echo 0> 檔案` 會被當成重新導向）。
- 舊版 agy 沒有 `login` 指令（會回 unexpected argument），顯示「版本太舊」和「更新…」。
- Codex 已移除（2026-12-29，使用者決定）；`hooks.rs` 的 `Tool::Codex` 只留著清掉以前加的通知。npm 裝的工具，沒有 Node.js 時先打開 nodejs.org。

## 發布

**一律用雲端打包**（`.github/workflows/build.yml`）：推上 `v<版本>` 標籤或手動執行，Windows 與 Mac 都在 GitHub 上做，結果在那次執行的 Artifacts。

```bash
cargo test && cargo clippy -- -D warnings && (cd app && ../.tools/flutter/bin/flutter analyze)
git tag v<版本> && git push origin v<版本>           # 觸發雲端打包
gh run download <執行編號> -D dist/<版本>             # 下載做好的檔案（含 sums/SHA256SUMS.txt）
# 實機測過再發布。SHA256SUMS.txt 由雲端的 sums job 產生，不要自己算
gh release create v<版本> dist/<版本>/windows/* dist/<版本>/macos/* dist/<版本>/sums/SHA256SUMS.txt
```

建置來源證明由 `sums` job 用 `actions/attest-build-provenance` 簽，不必手動處理；
發布後可以自己驗一次：`gh attestation verify dist/<版本>/windows/KumohaneAI-<版本>-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai`。

`build.yml` 裡的 action **一律鎖 commit SHA**，不要改回 `@v4` 這種可變標籤；
升級時用 `gh api repos/<owner>/<repo>/commits/<tag> --jq .sha` 取新 SHA，並把版本寫在註解。

在 Mac 上自己做 dmg：`tools/setup-mac.sh`（第一次；不要改用 brew 裝，Intel Mac 會從頭編譯還會換掉系統的 python3），再 `tools/package.sh`。
Flutter 放在 `.tools/flutter`（官方壓縮檔，不用 brew），版本要和 `build.yml` 的 `FLUTTER_VERSION` 一樣。

發布前確認：
- [ ] `Cargo.toml` 版本改了，README 的版本與下載連結也對
- [ ] 改版本後跑 `tools/make_res.sh` 重做 `assets/windows.res`（Windows 沒有 ziglang 時，用 Windows SDK 的 `rc.exe /nologo /fo windows.res app.rc`），不然 Windows 的 kumohane.exe 內容還是舊版本號（3.0.0 時就漏過）
- [ ] `app/pubspec.yaml` 的版本也跟著改（Mac 的 Info.plist 會自動帶入）
- [ ] 有加減套件就重跑 `tools/licenses.py`
- [ ] Windows 的安裝檔與免安裝版都有 `settings\` 資料夾（Flutter 的畫面）；Mac 的 App 裡有 `Contents/Resources/KumohaneSettings.app`
- [ ] `cargo test`、`cargo clippy` 都過
- [ ] **Windows 和 macOS 都真的打開看過**，不是只有編譯成功
- [ ] 五種狀態、四種大小、自動置右、拖曳、右鍵選單
- [ ] 設定視窗：打開、每一頁、小視窗、關掉後沒有留下程序；記憶體和上一版比沒有變多
- [ ] Windows：安裝 → 開啟 → 解除安裝，沒有留下開機啟動和 Claude Code 通知
- [ ] `strings` 檢查執行檔，沒有自己的使用者路徑
- [ ] git 提交的作者信箱是 GitHub 的 noreply
