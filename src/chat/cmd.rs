//! 畫面（Flutter）送給管家的指令

use serde::Deserialize;

/// 畫面送來的
#[derive(Deserialize, Debug)]
#[serde(tag = "cmd", rename_all = "camelCase")]
pub(super) enum Cmd {
    /// 角落的桌面寵物：要這個狀態（idle／working／waiting／happy）的動畫檔
    PetClip {
        state: String,
    },
    /// 選單「結束 Kumohane AI」：連桌面寵物一起結束
    QuitAll,
    /// 快速提問的「放大」：在完整的聊天視窗打開這段對話
    Expand,
    /// 快速提問點到外面：關掉；AI 還在回答就先藏起來，回答完再安靜結束（不打開聊天視窗）
    Dismiss,
    /// 貼上（⌘V／Ctrl+V）：剪貼簿裡有檔案或圖片就當附件，回 clipFiles（空的＝照一般文字貼上）
    Clip,
    /// 快速提問打開時問：剪貼簿裡有沒有可以當附件的圖片或檔案（沒有就不顯示「貼上」那一列），回 clipHas
    ClipHas,
    /// 選單「放大／縮小文字」
    Font {
        size: u32,
    },
    Ready,
    /// 打開設定視窗的「聊天」那一區
    Settings,
    /// 在這段對話裡搜尋（空字串＝取消）
    Find {
        q: String,
    },
    /// 在新視窗打開這個對話
    Window {
        id: String,
    },
    /// `id` 是「來源/編號」
    Open {
        id: String,
    },
    /// 在某個來源開新對話（沒給就用目前的來源）
    New {
        #[serde(default)]
        source: Option<String>,
        /// 選擇器指定的專案位置（沒給就沿用目前的）
        #[serde(default)]
        cwd: Option<String>,
    },
    Send {
        text: String,
        #[serde(default)]
        files: Vec<String>,
    },
    Stop,
    /// 模型、思考強度、權限模式；改了下一句話生效
    Opts {
        model: Option<String>,
        effort: Option<String>,
        mode: Option<String>,
    },
    /// 回答權限詢問：allow／always（這次對話都允許）／deny
    Answer {
        id: u64,
        choice: String,
    },
    /// 來源換圖示（None = 改回預設）
    Icon {
        source: String,
        path: Option<String>,
    },
    Rename {
        source: String,
        name: String,
    },
    Collapse {
        source: String,
        collapsed: bool,
    },
    /// 往上捲時要更早的訊息：目前最舊一則的位置
    Older {
        before: usize,
    },
    Pin {
        id: String,
        on: bool,
    },
    Retitle {
        id: String,
        title: String,
    },
    Delete {
        id: String,
    },
    /// 重新讀遠端的對話清單
    Refresh,
    AddSource {
        kind: String,
        name: String,
        #[serde(default)]
        host: String,
        #[serde(default)]
        jump: String,
        #[serde(default)]
        url: String,
        #[serde(default)]
        model: String,
        #[serde(default)]
        key: String,
        #[serde(default)]
        command: String,
    },
    RemoveSource {
        source: String,
    },
    /// Git 面板的動作（在目前對話的資料夾執行）
    Git {
        action: String,
        #[serde(default)]
        path: String,
        #[serde(default)]
        arg: String,
    },
}
