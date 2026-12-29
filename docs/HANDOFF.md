# 交接說明（2026-12-29，從公司 Windows 電腦交接回家裡）

> 給接手的 Claude Code：先讀這份，再讀 `.claude/skills/kintoun-dev/SKILL.md`（開發細節、踩過的坑、測試方法都在那裡）和 `docs/PLAN.md`（功能規劃）。

## 1. 目前進度

- 分支：`chat`（還沒合併到 `main`、還沒發新版）。公司電腦的修改全部都推上去了，最新一筆看 `git log`。
- 第二階段「AI 聊天」的功能大致都做好了：
  - 聊天視窗（Mac 用系統原生側欄和工具列，Windows 自己畫）
  - 快速提問（點人物或選單列圖示叫出；Siri 風格的玻璃、回答滑到螢幕中間偏上）
  - 新版台詞泡泡（深色半透明玻璃、有尾巴）
  - 設定合併成一條側欄：一般／聊天／桌面寵物／關於
  - Windows 自己畫的標題列（像新版記事本）
  - 按鈕的 Liquid Glass 果凍效果（`liquid_glass_widgets`）、Mac 工具列按鈕的彈簧效果
- 程式架構剛整理完：聊天畫面拆到 `app/lib/chat/`，Mac 原生程式一個元件一個檔，Rust 聊天管家拆成 `src/chat/{cmd,clipboard,launch}.rs`。

### 12-29 改的

- 新增 13 種介面語言；移除 Codex。
- Copilot、Antigravity 以前在終端機聊的對話會列在側欄，也可以刪除（移到垃圾桶）。
- **改名兩邊同步**：Claude Code（含 SSH）、Copilot、Antigravity；在工具裡 `/rename`，筋斗雲約 5 秒內跟上。
- **側欄轉圈圈**：在終端機用 Copilot、Antigravity 時也會轉，新對話會自己出現。
- 配色改成全域（聊天＋設定），「外觀」移到「一般」下面；Windows 視窗圓角。
- 聊天視窗右上角的設定按鈕、側欄連點兩下開新視窗、思考中的轉圈圈樣式。
- 修好：Mac 刪除對話會卡在「控制 Finder」的權限詢問；電腦很慢時快速提問剛送出的問題會消失。

檢查結果：Windows `cargo test` 66 過、Mac 65 過；兩邊 `flutter test` 12 過、`flutter analyze` 乾淨。公司 Windows、家裡 Windows、家裡 Mac 安裝的都已經是這一版。

## 2. 還沒驗證的

1. **Mac 真滑鼠操作**：改名、刪除、設定按鈕、開新視窗是直接送指令測的；側欄連點兩下、右上角設定按鈕還沒用滑鼠點過。
2. **SSH 遠端的雙向改名**：只有寫好，沒有實際連線測過。
3. **正開在終端機裡的對話**從筋斗雲改名：短時間測過 Claude Code 會留住新名字，開很久的可能被它寫回舊名。
4. **Windows**：視窗貼齊半邊螢幕時的圓角、快速提問裡 Ctrl+V 貼圖片、點桌面寵物、關掉寵物後的右鍵選單。
5. **家裡 Mac 沒裝 Copilot**，Copilot 只在 Windows 測過。
6. 這批修改還沒做 Code Review。`cargo clippy -- -D warnings` 之前卡在 `src/canvas.rs:199`，還沒修，要先問使用者。

## 3. 使用者接下來可能會提的

- 看過實機後的外觀和手感調整（通常會附截圖）。
- 發布新版：雲端打包（GitHub Actions `build` workflow）→ 更新 README → 發 Release。發布前要做 Code Review、Mac 和 Windows 都要測。
- Live2D 匯入：**暫緩**，原因在 `docs/PLAN.md`（授權問題）。

## 4. 一定要遵守的規則

- 用**繁體中文**回答，語氣用七龍珠隨機角色，偶爾附一句日文（標假名）。用簡單的話，不用專有名詞，回覆要簡潔。
- **回報完成之前，一定要在「已安裝的 App」裡照使用者的步驟實際點過每一項**。之前好幾次「說好了但其實不能用」，使用者很在意這點。
- 大改之後：Code Review → Windows 也要測 → 再 push。
- macOS 能用系統原生元件就用原生；Windows 自己畫。按鈕用 `liquid_glass_widgets`。
- 動畫品質不能變差。
- 公開儲存庫：**不能放個人資料**（帳號、IP、信箱、金鑰）。
- commit 的信箱用 GitHub 的 noreply（看 `git log` 的作者就知道），訊息結尾加 `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`。
- 不要動使用者的帳號、登入、系統設定（例如登出 AI 工具、更新 agy），要先問。
- 改了開發方式或踩到新的坑，就更新 `.claude/skills/kintoun-dev/SKILL.md`。

## 5. 換電腦要注意

- **Windows 測試機在使用者家裡**，連線方式只記在家裡那台 Mac 上。
- 換到另一台電腦先 `git pull`，再重新建置；測試前要把 App 完全關掉重開，不然看到的還是舊版。
- Windows 測試的坑（不要用 Win+D、模擬按鍵送不進去、使用者有一個永遠在最上層的終端機不要打字進去）都寫在 SKILL.md。
- 公司電腦要先裝好 Rust、Flutter（版本看 SKILL.md）才能在本機編譯；只改程式的話也可以直接用雲端打包。
- Mac 的截圖、模擬點擊需要終端機有「螢幕錄製」和「輔助使用」權限，權限開了要**重開終端機**才生效。
