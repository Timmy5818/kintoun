//! 全部設定。桌面上的寵物負責存檔；設定視窗只送修改過來。
//! 檔案可能是舊版、壞掉或來自別人的備份，所以讀進來一律先 `sanitize`。

use serde::{Deserialize, Serialize};
use std::{
    collections::HashSet,
    fs,
    path::{Path, PathBuf},
};

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Level {
    Top,
    Normal,
    Bottom,
}

impl Level {
    pub const ALL: [Level; 3] = [Level::Top, Level::Normal, Level::Bottom];
}

#[derive(Clone, Copy, PartialEq, Eq, Debug, Hash, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Trigger {
    Think,
    Tool,
    Ask,
    Done,
    Idle,
    App,
    Time,
    Away,
    Free,
}

impl Trigger {
    /// 可以用在好幾個狀態（各自設定內容）
    fn shared(self) -> bool {
        matches!(self, Trigger::App | Trigger::Time)
    }
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct AppRef {
    /// macOS 是 bundle id，Windows 是執行檔名稱
    pub id: String,
    pub name: String,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Slot {
    /// 0 每天、1 平日、2 週末
    pub days: u8,
    /// 從午夜起算的分鐘；from >= to 代表跨到隔天
    pub from: u16,
    pub to: u16,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
#[serde(default)]
pub struct Line {
    pub text: String,
    pub font: String,
    pub size: u8,
    pub color: String,
}

impl Default for Line {
    fn default() -> Self {
        Line {
            text: String::new(),
            font: String::new(),
            size: 13,
            color: "#1a1a1a".into(),
        }
    }
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
#[serde(default)]
pub struct StateCfg {
    pub key: String,
    /// 內建狀態留空，名稱跟著介面語言
    pub name: String,
    pub character: String,
    pub when: Vec<Trigger>,
    pub apps: Vec<AppRef>,
    pub times: Vec<Slot>,
    pub lines: Vec<Line>,
}

impl Default for StateCfg {
    fn default() -> Self {
        StateCfg {
            key: String::new(),
            name: String::new(),
            character: GOKU.into(),
            when: vec![],
            apps: vec![],
            times: vec![],
            lines: vec![],
        }
    }
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
#[serde(default)]
pub struct Profile {
    pub name: String,
    /// 多久沒動電腦（分）、多久沒用 AI（分）、做完後顯示多久（秒）
    pub away: u16,
    pub idle: u16,
    pub done: u16,
    /// 程式要在最前面才算
    pub front: bool,
    pub states: Vec<StateCfg>,
}

#[derive(Clone, Copy, PartialEq, Debug, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct Tools {
    pub claude: bool,
    pub copilot: bool,
    pub antigravity: bool,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Custom {
    pub id: u32,
    pub name: String,
    pub on: bool,
    /// true = API 轉接，false = 執行指令
    pub relay: bool,
    pub url: String,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
#[serde(default)]
pub struct Config {
    pub version: u8,
    pub height: u32,
    pub opacity: u8,
    pub level: Level,
    pub auto_right: bool,
    pub locked: bool,
    pub click_through: bool,
    pub talk: bool,
    pub kana: bool,
    /// sys、zh、ja、en
    pub lang: String,
    /// 設定視窗的縮放（%）
    pub scale: u16,
    pub check_updates: bool,
    /// 人物方框的左上角（螢幕座標）
    pub origin: Option<(f64, f64)>,
    pub ai_on: bool,
    pub tools: Tools,
    pub custom: Vec<Custom>,
    /// 聊天裡自己加的 AI 來源，哪些不要讓桌面寵物跟著動（沒列出來的都會）
    pub chat_sources_off: Vec<String>,
    pub next_id: u32,
    pub profile: String,
    pub profiles: Vec<Profile>,
    /// 顯示桌面寵物；關掉就只用聊天（人物不畫、不跑動畫）
    pub pet: bool,
    /// 點人物打開聊天視窗（關掉時點一下是說話）
    pub click_chat: bool,
    /// 全域快捷鍵 ⌥Space／Alt+Space 打開聊天
    pub hotkey: bool,
    /// 玻璃效果："full"＝完整 Liquid Glass（會折射，改用 Impeller 畫，較吃記憶體）；"lite"＝霧面玻璃（省記憶體）
    pub glass: String,
    /// 開機自動啟動時也打開聊天視窗（自己點開程式時一定會打開）
    pub chat_at_login: bool,
    /// 打開聊天的快捷鍵，例如 "Alt+Space"、"Ctrl+Shift+KeyK"
    pub hotkey_keys: String,
    /// 送出訊息："enter"（Shift+Enter 換行）或 "mod_enter"（⌘／Ctrl+Enter 送出，Enter 換行）
    pub send_key: String,
    /// 語音輸入的語言，空的＝跟系統
    pub speech_lang: String,
    /// 聊天視窗的深淺色："system"、"light"、"dark"
    pub chat_theme: String,
    /// 聊天文字大小（12～20）
    pub chat_font: u32,
    /// 聊天的字體（空的＝系統字體）、程式碼字體（空的＝Menlo／Consolas）
    pub chat_font_family: String,
    pub chat_code_font: String,
    /// 粗細（300～700）、行高（80～200%）、字距（-10～30，單位 0.1 點）
    pub chat_font_weight: u32,
    pub chat_line_height: u32,
    pub chat_letter_spacing: i32,
    /// 點桌面寵物的快速提問要送去哪："new"＝開新對話、"session"＝接著指定的對話
    pub quick_target: String,
    /// 指定的對話（來源/編號）
    pub quick_session: String,
    /// 開新對話時用哪個 AI 來源、哪個專案資料夾（空的＝上次用的）
    pub quick_source: String,
    pub quick_cwd: String,
    /// 快速提問：點到外面就關閉、出現的位置（pet＝人物旁邊、center＝螢幕中間）、彈出動畫
    pub quick_autoclose: bool,
    pub quick_place: String,
    pub quick_anim: bool,
    /// 配色方案（空的＝系統預設）、粗體粗細（500～900）、連字、備用字體
    pub chat_scheme: String,
    pub chat_bold_weight: u32,
    pub chat_ligatures: bool,
    pub chat_fallback_font: String,
    /// 程式碼字的大小（70～150%）、內容最寬多寬（560～1400）、段落間距（50～250%）
    pub chat_code_scale: u32,
    pub chat_width: u32,
    pub chat_para: u32,
    /// 聊天視窗的背景圖（設定資料夾裡 chat-bg/ 的副本，空的＝沒有）
    pub chat_bg: String,
    /// 背景不透明度（0～100）
    pub chat_bg_opacity: u32,
    /// 怎麼放："cover" 填滿裁切、"contain" 完整顯示、"fill" 拉伸、"center" 原尺寸置中、"tile" 並排
    pub chat_bg_fit: String,
    /// 放大（100～400%），配合位置就是裁切
    pub chat_bg_zoom: u32,
    /// 位置（-100～100，0 是正中間）
    pub chat_bg_x: i32,
    pub chat_bg_y: i32,
    /// 模糊（0～30）
    pub chat_bg_blur: u32,
    /// 在聊天視窗角落顯示桌面寵物（要有裝桌面寵物）
    pub chat_pet: bool,
    /// 哪個角落："br"、"bl"、"tr"、"tl"
    pub chat_pet_corner: String,
    /// 大小（48～160 點；畫面上最多佔視窗短邊的 25%）
    pub chat_pet_size: u32,
    /// 點人物打開的小聊天視窗大小
    pub chat_mini_w: u32,
    pub chat_mini_h: u32,
}

impl Config {
    /// 開畫面程式時要帶的環境變數：玻璃效果與畫圖引擎
    /// 畫面程式的參數：macOS 用 -AppleLanguages 讓系統自己的字（選單裡的聽寫、存檔視窗…）跟著介面語言
    pub fn ui_args(&self) -> Vec<String> {
        if !cfg!(target_os = "macos") {
            return Vec::new();
        }
        let l = crate::i18n::Lang::pick(&self.lang).apple();
        vec!["-AppleLanguages".into(), format!("({l})")]
    }

    pub fn glass_env(&self) -> Vec<(&'static str, &'static str)> {
        let full = self.glass != "lite";
        let mut v = vec![("KINTOUN_GLASS", if full { "full" } else { "lite" })];
        if full {
            // Windows 的 runner 看 GOKU_RENDER；macOS 的引擎看 FLUTTER_ENGINE_SWITCHES
            v.push(("GOKU_RENDER", "impeller"));
            v.push(("FLUTTER_ENGINE_SWITCHES", "1"));
            v.push(("FLUTTER_ENGINE_SWITCH_1", "enable-impeller=true"));
        }
        v
    }
}

pub const GOKU: &str = "goku";
pub const BUILTIN_STATES: [&str; 5] = ["working", "happy", "sleeping", "waiting", "idle"];
pub const MAX_CHARS: usize = 120;
const MAX_STATES: usize = 60;
const MAX_LINES: usize = 60;
const VERSION: u8 = 2;

impl Default for Profile {
    fn default() -> Self {
        use Trigger::*;
        let st = |key: &str, when: &[Trigger], lines: &[&str]| StateCfg {
            key: key.into(),
            when: when.to_vec(),
            lines: lines
                .iter()
                .map(|t| Line {
                    text: (*t).into(),
                    ..Line::default()
                })
                .collect(),
            ..StateCfg::default()
        };
        Profile {
            name: "預設".into(),
            away: 15,
            idle: 30,
            done: 8,
            front: false,
            states: vec![
                st(
                    "working",
                    &[Think, Tool],
                    &[
                        "オラ、わくわくしてきたぞ！\n我開始興奮起來了！",
                        "いまから{本気|ほんき}{出|だ}すぞ！\n現在要拿出真本事了！",
                    ],
                ),
                st(
                    "happy",
                    &[Done, Free],
                    &[
                        "やったー！\n成功啦！",
                        "さすがだな！\n真有你的！",
                        "おっす！オラ{悟空|ごくう}！\n嘿！我是悟空！",
                        "もっと{強|つよ}いやつと{戦|たたか}いてえ！\n好想跟更強的傢伙打一場！",
                    ],
                ),
                st("sleeping", &[Idle, Away], &["むにゃむにゃ…\n呼嚕呼嚕…"]),
                st("waiting", &[Ask], &["どうする？\n換你決定囉！"]),
                st(
                    "idle",
                    &[],
                    &[
                        "{腹|はら}へったなあ…\n肚子餓了啊…",
                        "そろそろ{寝|ね}たほうがいいぞ\n差不多該去睡了喔",
                    ],
                ),
            ],
        }
    }
}

impl Default for Config {
    fn default() -> Self {
        Config {
            version: VERSION,
            height: 280,
            opacity: 100,
            level: Level::Top,
            auto_right: true,
            locked: false,
            click_through: false,
            talk: true,
            kana: true,
            lang: "sys".into(),
            scale: 100,
            check_updates: false,
            origin: None,
            ai_on: true,
            tools: Tools::default(),
            custom: vec![],
            next_id: 1,
            profile: "預設".into(),
            profiles: vec![Profile::default()],
            pet: true,
            click_chat: true,
            hotkey: true,
            glass: "full".into(),
            chat_at_login: false,
            hotkey_keys: "Alt+Space".into(),
            send_key: "enter".into(),
            speech_lang: String::new(),
            chat_theme: "system".into(),
            chat_font: 14,
            chat_font_family: String::new(),
            chat_code_font: String::new(),
            chat_font_weight: 400,
            chat_line_height: 100,
            chat_letter_spacing: 0,
            quick_target: "new".into(),
            quick_session: String::new(),
            quick_source: String::new(),
            quick_cwd: String::new(),
            quick_autoclose: true,
            quick_place: "pet".into(),
            quick_anim: true,
            chat_scheme: String::new(),
            chat_bold_weight: 600,
            chat_ligatures: true,
            chat_fallback_font: String::new(),
            chat_code_scale: 100,
            chat_width: 760,
            chat_para: 100,
            chat_bg: String::new(),
            chat_bg_opacity: 35,
            chat_bg_fit: "cover".into(),
            chat_bg_zoom: 100,
            chat_bg_x: 0,
            chat_bg_y: 0,
            chat_bg_blur: 0,
            chat_pet: false,
            chat_pet_corner: "br".into(),
            chat_pet_size: 96,
            chat_sources_off: vec![],
            chat_mini_w: 460,
            chat_mini_h: 620,
        }
    }
}

/// 安裝時勾選的元件：(桌面寵物, AI 聊天)。
/// 安裝檔會在固定的地方放記號；沒有記號（自己編譯、舊版安裝）就兩個都有。
pub fn components() -> (bool, bool) {
    // 開發測試用：KINTOUN_COMPONENTS=chat｜pet｜both，假裝只裝了某一個
    if let Ok(v) = std::env::var("KINTOUN_COMPONENTS") {
        return match v.as_str() {
            "chat" => (false, true),
            "pet" => (true, false),
            _ => (true, true),
        };
    }
    // Mac 的 dmg：全部都有
    let all = |e: PathBuf| Some(e.parent()?.parent()?.join("Resources/all").exists());
    if cfg!(target_os = "macos") && std::env::current_exe().ok().and_then(all) == Some(true) {
        return (true, true);
    }
    let Some(d) = marks().filter(|d| d.is_dir()) else {
        return (true, true);
    };
    match (d.join("pet").exists(), d.join("chat").exists()) {
        (false, false) => (true, true),
        x => x,
    }
}

/// 安裝檔放記號的資料夾
fn marks() -> Option<PathBuf> {
    if cfg!(target_os = "macos") {
        return Some("/Library/Application Support/KumohaneAI/components".into());
    }
    Some(std::env::current_exe().ok()?.parent()?.join("components"))
}

/// 第一次打開：用安裝時選的語言
fn first() -> Config {
    let l = marks().and_then(|d| fs::read_to_string(d.join("lang")).ok()).unwrap_or_default();
    let mut c = Config { lang: l.trim().into(), ..Config::default() };
    c.sanitize(); // 空的、不認得的會變回跟著系統
    c
}

/// 設定資料夾；測試時可用 KINTOUN_DIR 換地方
pub fn dir() -> PathBuf {
    // 測試不能碰使用者真的設定資料夾（以前跑測試會順便觸發搬家）
    #[cfg(test)]
    if std::env::var_os("KINTOUN_DIR").is_none() {
        return std::env::temp_dir().join(format!("kumohane-test-{}", std::process::id()));
    }
    std::env::var_os("KINTOUN_DIR").map_or_else(
        || {
            let base = dirs::config_dir().unwrap_or_else(std::env::temp_dir);
            let new = base.join("KumohaneAI");
            adopt_old_dir(&base, &new);
            new
        },
        PathBuf::from,
    )
}

/// 3.0.0 以前這個資料夾叫 Kintoun（筋斗雲），1.2.0 以前叫 GokuPet。整個改名搬過來，使用者的設定、匯入的人物、
/// 備份都不會不見。只在第一次呼叫時檢查，之後不再碰硬碟。
///
/// 判斷「還沒接手」的依據是**新資料夾裡沒有 `settings.json`**，不是「新資料夾
/// 不存在」。啟動流程會先 `create_dir_all(dir())` 再開 `lock`，所以只要有一次
/// 搬家失敗（舊資料夾被前一版佔住是常見狀況），新資料夾就已經被建出來了；
/// 若用「不存在」當條件，之後每次啟動都會略過，舊設定永遠變成孤兒。
fn adopt_old_dir(base: &std::path::Path, new: &std::path::Path) {
    static ONCE: std::sync::Once = std::sync::Once::new();
    ONCE.call_once(|| {
        // 先找 3.0.0 以前的「筋斗雲」（Kintoun），再找 1.2.0 以前的 GokuPet
        let Some(old) = ["Kintoun", "GokuPet"].iter().map(|n| base.join(n)).find(|d| d.join("settings.json").exists()) else {
            return;
        };
        if new.join("settings.json").exists() {
            return;
        }
        // 整包改名最快，也不會留下兩份
        if !new.exists() && fs::rename(&old, new).is_ok() {
            return;
        }
        // 改不動（新資料夾已存在、或舊的被佔住）就逐檔搬。個別檔案失敗就跳過，
        // 只要 settings.json 還沒搬成功，下次啟動就會再試一遍。
        if fs::create_dir_all(new).is_ok() {
            adopt_entries(&old, new);
        }
    });
}

/// 把 `from` 底下的東西複製進 `to`，已經存在的不覆蓋，個別失敗就跳過。
/// `DirEntry::file_type` 不會追符號連結，所以不會繞圈。
fn adopt_entries(from: &std::path::Path, to: &std::path::Path) {
    let Ok(entries) = fs::read_dir(from) else {
        return;
    };
    for entry in entries.flatten() {
        let dst = to.join(entry.file_name());
        if dst.exists() {
            continue;
        }
        match entry.file_type() {
            Ok(t) if t.is_dir() => {
                if fs::create_dir_all(&dst).is_ok() {
                    adopt_entries(&entry.path(), &dst);
                }
            }
            Ok(_) => {
                let _ = fs::copy(entry.path(), &dst);
            }
            Err(_) => {}
        }
    }
}

/// 只留英數與 - _，可以安全放進檔名與網址
pub fn is_key(s: &str) -> bool {
    (1..=64).contains(&s.len())
        && s.bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
}

fn clip_text(s: &mut String, max: usize) {
    s.retain(|c| c == '\n' || !c.is_control());
    if s.chars().count() > max {
        *s = s.chars().take(max).collect();
    }
}

fn one_line(s: &mut String, max: usize) {
    s.retain(|c| !c.is_control());
    clip_text(s, max);
    *s = s.trim().to_owned();
}

fn is_color(s: &str) -> bool {
    s.len() == 7 && s.starts_with('#') && s[1..].bytes().all(|b| b.is_ascii_hexdigit())
}

impl Profile {
    fn sanitize(&mut self) {
        one_line(&mut self.name, 30);
        if self.name.is_empty() {
            self.name = "設定檔".into();
        }
        self.away = self.away.clamp(1, 999);
        self.idle = self.idle.clamp(1, 999);
        self.done = self.done.clamp(1, 999);
        let mut keys = HashSet::new();
        self.states
            .retain(|s| is_key(&s.key) && keys.insert(s.key.clone()));
        for (i, key) in BUILTIN_STATES.into_iter().enumerate() {
            if !keys.contains(key) {
                let at = i.min(self.states.len());
                self.states.insert(
                    at,
                    StateCfg {
                        key: key.into(),
                        ..StateCfg::default()
                    },
                );
            }
        }
        let mut n = 0;
        self.states.retain(|s| {
            BUILTIN_STATES.contains(&s.key.as_str()) || {
                n += 1;
                n <= MAX_STATES
            }
        });
        let (mut used, mut apps) = (HashSet::new(), HashSet::new());
        for s in &mut self.states {
            one_line(&mut s.name, 20);
            if s.name.is_empty() && !BUILTIN_STATES.contains(&s.key.as_str()) {
                s.name = s.key.clone();
            }
            if !is_key(&s.character) {
                s.character = GOKU.into();
            }
            let mut own = HashSet::new();
            // 一個時機只能屬於一個狀態
            s.when
                .retain(|t| own.insert(*t) && (t.shared() || used.insert(*t)));
            s.apps.truncate(30);
            for a in &mut s.apps {
                one_line(&mut a.id, 200);
                one_line(&mut a.name, 80);
            }
            let on = s.when.contains(&Trigger::App);
            s.apps
                .retain(|a| !a.id.is_empty() && (!on || apps.insert(a.id.clone())));
            s.times.truncate(20);
            for t in &mut s.times {
                t.days = t.days.min(2);
                t.from = t.from.min(1439);
                t.to = t.to.min(1439);
            }
            s.lines.truncate(MAX_LINES);
            for l in &mut s.lines {
                clip_text(&mut l.text, 1000);
                one_line(&mut l.font, 40);
                l.size = l.size.clamp(10, 28);
                if !is_color(&l.color) {
                    l.color = Line::default().color;
                }
            }
        }
    }

    pub fn state(&self, key: &str) -> Option<&StateCfg> {
        self.states.iter().find(|s| s.key == key)
    }
}

impl Config {
    pub fn sanitize(&mut self) {
        self.version = VERSION;
        self.height = self.height.clamp(80, 600);
        self.opacity = self.opacity.clamp(20, 100);
        self.scale = self.scale.clamp(75, 200);
        self.chat_font = self.chat_font.clamp(12, 20);
        for f in [&mut self.chat_font_family, &mut self.chat_code_font, &mut self.chat_fallback_font, &mut self.chat_scheme] {
            if f.len() > 100 || f.chars().any(char::is_control) {
                f.clear();
            }
        }
        self.chat_font_weight = (self.chat_font_weight.clamp(300, 700) / 100) * 100;
        self.chat_line_height = self.chat_line_height.clamp(80, 200);
        self.chat_letter_spacing = self.chat_letter_spacing.clamp(-10, 30);
        self.chat_bold_weight = (self.chat_bold_weight.clamp(500, 900) / 100) * 100;
        self.chat_code_scale = self.chat_code_scale.clamp(70, 150);
        self.chat_width = self.chat_width.clamp(560, 1400);
        self.chat_para = self.chat_para.clamp(50, 250);
        if self.quick_place != "center" {
            self.quick_place = "pet".into();
        }
        if self.quick_target != "session" {
            self.quick_target = "new".into();
        }
        for f in [&mut self.quick_session, &mut self.quick_source, &mut self.quick_cwd] {
            if f.len() > 2000 || f.chars().any(char::is_control) {
                f.clear();
            }
        }
        // 背景圖只能是設定資料夾 chat-bg/ 裡的檔案
        let bg_dir = dir().join("chat-bg");
        // 只能是 chat-bg/ 底下的檔案本身：不能有 ..（不然 chat-bg/../../別的檔案 也會通過，換背景時會被刪掉）
        let p = Path::new(&self.chat_bg);
        let inside = p.parent() == Some(bg_dir.as_path())
            && p.components().all(|c| !matches!(c, std::path::Component::ParentDir | std::path::Component::CurDir));
        if !self.chat_bg.is_empty() && !inside {
            self.chat_bg.clear();
        }
        self.chat_bg_opacity = self.chat_bg_opacity.min(100);
        if !["cover", "contain", "fill", "center", "tile"].contains(&self.chat_bg_fit.as_str()) {
            self.chat_bg_fit = "cover".into();
        }
        self.chat_bg_zoom = self.chat_bg_zoom.clamp(100, 400);
        self.chat_bg_x = self.chat_bg_x.clamp(-100, 100);
        self.chat_bg_y = self.chat_bg_y.clamp(-100, 100);
        self.chat_bg_blur = self.chat_bg_blur.min(30);
        if !["br", "bl", "tr", "tl"].contains(&self.chat_pet_corner.as_str()) {
            self.chat_pet_corner = "br".into();
        }
        self.chat_pet_size = self.chat_pet_size.clamp(48, 160);
        self.chat_mini_w = self.chat_mini_w.clamp(360, 900);
        self.chat_mini_h = self.chat_mini_h.clamp(400, 1000);
        if !["full", "lite"].contains(&self.glass.as_str()) {
            self.glass = "full".into();
        }
        if !["enter", "mod_enter"].contains(&self.send_key.as_str()) {
            self.send_key = "enter".into();
        }
        if !["system", "light", "dark"].contains(&self.chat_theme.as_str()) {
            self.chat_theme = "system".into();
        }
        if self.hotkey_keys.trim().is_empty() || self.hotkey_keys.len() > 40 {
            self.hotkey_keys = "Alt+Space".into();
        }
        if crate::i18n::Lang::from_code(&self.lang).is_none() {
            self.lang = "sys".into();
        }
        if self
            .origin
            .is_some_and(|(x, y)| !x.is_finite() || !y.is_finite())
        {
            self.origin = None;
        }
        self.chat_sources_off.retain(|s| is_key(s));
        self.chat_sources_off.truncate(100);
        self.custom.truncate(20);
        let mut ids = HashSet::new();
        self.custom.retain(|c| c.id > 0 && ids.insert(c.id));
        for c in &mut self.custom {
            one_line(&mut c.name, 40);
            one_line(&mut c.url, 300);
        }
        // 編號不重複使用，舊的轉接網址才不會指到別的連動
        self.next_id = self.next_id.max(ids.iter().max().map_or(1, |m| m + 1));
        self.profiles.truncate(30);
        if self.profiles.is_empty() {
            self.profiles.push(Profile::default());
        }
        let mut names = HashSet::new();
        for p in &mut self.profiles {
            p.sanitize();
            p.name = unique(&p.name, |n| names.contains(n));
            names.insert(p.name.clone());
        }
        if !names.contains(&self.profile) {
            self.profile = self.profiles[0].name.clone();
        }
    }

    pub fn active(&self) -> &Profile {
        self.profiles
            .iter()
            .find(|p| p.name == self.profile)
            .unwrap_or(&self.profiles[0])
    }

    fn path() -> PathBuf {
        dir().join("settings.json")
    }

    /// 第二個值：是不是從 1.0 升級上來的（要檢查舊的 Claude Code 連動）
    pub fn load() -> (Self, bool) {
        let Ok(bytes) = fs::read(Self::path()) else {
            return (first(), false);
        };
        // 用 Windows 的記事本存過的檔案開頭會有 BOM（EF BB BF），JSON 讀不進去；先拿掉
        let bytes = bytes.strip_prefix(b"\xEF\xBB\xBF").unwrap_or(&bytes);
        let Ok(v) = serde_json::from_slice::<serde_json::Value>(bytes) else {
            // 壞掉的檔案留一份，不要默默蓋掉
            let _ = fs::copy(Self::path(), dir().join("settings.broken.json"));
            return (Self::default(), false);
        };
        let old = v.get("version").is_none();
        let follow = v
            .get("follow_claude")
            .and_then(|f| f.as_bool())
            .unwrap_or(true);
        let mut c = serde_json::from_value::<Config>(v).unwrap_or_else(|_| {
            let _ = fs::copy(Self::path(), dir().join("settings.broken.json"));
            Config::default()
        });
        if old {
            c.lang = "zh".into(); // 1.0 只有中文，升級後不要突然變成別的語言
            c.ai_on = follow;
        }
        c.sanitize();
        (c, old)
    }

    pub fn save(&self) -> std::io::Result<()> {
        fs::create_dir_all(dir())?;
        // 先寫到旁邊再換過去，寫到一半當掉也不會弄壞原檔
        let tmp = dir().join("settings.json.tmp");
        fs::write(&tmp, serde_json::to_vec_pretty(self)?)?;
        fs::rename(tmp, Self::path())
    }
}

/// 名稱重複就在後面加數字
pub fn unique(name: &str, taken: impl Fn(&str) -> bool) -> String {
    if !taken(name) {
        return name.to_owned();
    }
    (2..)
        .map(|i| format!("{name} {i}"))
        .find(|n| !taken(n))
        .expect("數字用不完")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn upgrades_old_settings() {
        let v = r#"{"height":360,"auto_right":true,"level":"bottom","follow_claude":true,
            "talk":true,"origin":[10,20],"state_file":null}"#;
        let mut c: Config = serde_json::from_str(v).unwrap();
        c.sanitize();
        assert_eq!(
            (c.height, c.level, c.origin),
            (360, Level::Bottom, Some((10.0, 20.0)))
        );
        assert_eq!(c.active().states.len(), 5);
    }

    #[test]
    fn default_is_already_clean() {
        let mut c = Config::default();
        c.sanitize();
        assert_eq!(c, Config::default());
    }

    #[test]
    fn repairs_hostile_input() {
        let mut c = Config::default();
        c.height = 99999;
        c.profile = "沒有這個".into();
        let p = &mut c.profiles[0];
        p.states[1].when.push(Trigger::Think); // 已經給 working
        p.states[2].character = "../../etc".into();
        p.states.push(StateCfg {
            key: "../x".into(),
            ..Default::default()
        });
        p.states[0].lines[0].color = "red;}".into();
        p.states[0].lines[0].size = 200;
        let copy = c.profiles[0].clone();
        c.profiles.push(copy);
        c.custom = vec![Custom {
            id: 7,
            name: "a\nb".into(),
            on: true,
            relay: true,
            url: "x".into(),
        }];
        c.sanitize();
        assert_eq!((c.height, c.profile.as_str(), c.next_id), (600, "預設", 8));
        assert_eq!(c.profiles[1].name, "預設 2");
        let p = &c.profiles[0];
        assert!(!p.states[1].when.contains(&Trigger::Think));
        assert_eq!(p.states[2].character, GOKU);
        assert!(p.states.iter().all(|s| is_key(&s.key)));
        assert_eq!(
            (
                p.states[0].lines[0].color.as_str(),
                p.states[0].lines[0].size
            ),
            ("#1a1a1a", 28)
        );
        assert_eq!(c.custom[0].name, "ab");
    }
}
