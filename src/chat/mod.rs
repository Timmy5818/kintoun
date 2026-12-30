//! 聊天視窗的管家（`kintoun --chat`）：打開 Flutter 畫面，幫畫面跑 AI 工具、讀舊對話。
//! 和設定視窗一樣，畫面只負責顯示，資料都在這裡。畫面關了，這裡和正在跑的 AI 一起結束。
//!
//! 「來源」是一個 AI 的位置：本機 Claude Code、SSH 遠端的 Claude Code、agy／Copilot（ACP）、
//! 自訂 AI 網址。側欄每個來源一段；對話的編號在畫面上是「來源/編號」。

mod acp;
mod clipboard;
mod cmd;
mod launch;
mod running;
mod api;
pub mod auth;
pub mod backup;
pub mod approve;
mod claude;
mod git;
mod history;
pub mod prefs;
pub mod remote;
pub mod store;
mod tools;

use crate::{
    link,
    sessions::{self, Act},
};
use clipboard::{clip_files, clip_has_files};
use cmd::Cmd;
pub use launch::restart_window;
use launch::{open_chat_window, open_in_chat, single};
use serde_json::{Value, json};
use std::{
    collections::{BTreeMap, BTreeSet, HashMap},
    io::Write,
    path::PathBuf,
    process::{Child, ChildStdin, Command, Stdio},
    sync::mpsc,
    thread,
    time::Instant,
};

/// 打開對話時先給最後幾則，往上捲再慢慢給，長對話也不會一次吃掉大量記憶體
const PAGE: usize = 30;

enum Event {
    Ui(Option<Cmd>),
    /// 第幾次啟動的 AI 送來的（舊的已經停掉的就不理）
    Ai(u64, claude::Ev),
    Ask(approve::Ask),
    /// 遠端的對話清單讀好了
    Listed(String, Result<Vec<history::Item>, String>),
    /// 遠端的整段對話讀好了
    Loaded(String, String, Vec<Value>),
    Git(Value),
    /// 又有人要打開聊天：把視窗叫到最前面（true = 小視窗，從點人物來的）
    Focus(bool),
    /// 快速提問按了放大：打開這段對話（來源/編號）
    OpenKey(String),
    /// 換了玻璃效果：關掉重開，回到同一段對話
    Restart,
}

struct Ui {
    child: Child,
    input: ChildStdin,
}

impl Ui {
    /// `kind`："chat"＝聊天視窗、"quick"＝快速提問
    fn open(tx: mpsc::Sender<Event>, kind: &str) -> std::io::Result<Self> {
        let exe = crate::settings_window::ui_exe()
            .ok_or_else(|| std::io::Error::other("找不到畫面程式"))?;
        let mut child = Command::new(exe)
            .env("KINTOUN_UI", kind)
            .envs(crate::config::Config::load().0.glass_env())
            .args(crate::config::Config::load().0.ui_args())
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(if cfg!(debug_assertions) {
                Stdio::inherit()
            } else {
                Stdio::null()
            })
            .spawn()?;
        let (Some(input), Some(out)) = (child.stdin.take(), child.stdout.take()) else {
            return Err(std::io::Error::other("沒有管線"));
        };
        link::listen(out, move |m| {
            let _ = tx.send(Event::Ui(m));
        });
        Ok(Ui { child, input })
    }

    fn call(&mut self, f: &str, arg: &Value) {
        if cfg!(debug_assertions) {
            eprintln!(
                "→ {f} {}",
                arg.to_string().chars().take(160).collect::<String>()
            );
        }
        let mut b = serde_json::to_vec(&json!({"call": f, "arg": arg})).unwrap_or_default();
        b.push(b'\n');
        let _ = self.input.write_all(&b).and_then(|()| self.input.flush());
    }
}

impl Drop for Ui {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

/// 一個來源怎麼跑
#[derive(Clone, Debug)]
enum Backend {
    /// Claude Code；有 Ssh 就是遠端
    Claude(Option<remote::Ssh>),
    /// 支援 ACP 的 AI 指令，例如 `agy acp`
    Acp(String),
    Api {
        url: String,
        model: String,
    },
}

#[derive(Clone, Debug)]
struct Source {
    id: String,
    name: String,
    symbol: &'static str,
    backend: Backend,
    removable: bool,
}

impl Source {
    /// 這個來源的紀錄是不是我們自己存的
    fn stored(&self) -> bool {
        matches!(self.backend, Backend::Acp(_) | Backend::Api { .. })
    }
}

enum Runner {
    Claude(claude::Run),
    Acp(acp::Acp),
    Api(#[allow(dead_code)] api::Call),
}

/// 等使用者回答的權限詢問
enum Pending {
    Mcp(approve::Ask),
    Acp {
        rpc: Value,
        allow: Option<String>,
        always: Option<String>,
        reject: Option<String>,
    },
}

/// 目前打開的對話
struct Cur {
    source: String,
    id: Option<String>,
    /// 全部訊息（只在管家這邊；畫面一次拿一頁）
    msgs: Vec<Value>,
    cwd: String,
    title: String,
    run: Option<Runner>,
    round: u64,
    /// 正在產生的回覆（自己存紀錄的來源，結束時存進 msgs）
    live: Vec<Value>,
    /// 送出後、AI 還沒回答完
    answering: bool,
    /// 回答到一半換了模型或權限：這次回答完就重新啟動
    stale: bool,
    /// AI 工具自己存的對話（agy、Copilot 在終端機聊的）：內容請它重播，我們不另外存一份
    theirs: bool,
    /// theirs 的內容讀進來了沒
    loaded: bool,
    /// 前幾則已經存在硬碟上；硬碟比這個多，就是別的視窗加的
    saved: usize,
}

impl Cur {
    fn new(source: &str, cwd: String) -> Self {
        Cur {
            source: source.into(),
            id: None,
            msgs: vec![],
            cwd,
            title: String::new(),
            run: None,
            round: 0,
            live: vec![],
            answering: false,
            stale: false,
            theirs: false,
            loaded: false,
            saved: 0,
        }
    }
}

struct Chat {
    tx: mpsc::Sender<Event>,
    ui: Ui,
    root: Option<PathBuf>,
    path: Option<String>,
    prefs: prefs::Prefs,
    gate: Option<approve::Gate>,
    asks: BTreeMap<u64, Pending>,
    ask_id: u64,
    /// 這次對話已經按過「都允許」的工具
    allowed: BTreeSet<String>,
    /// 遠端來源的清單（讀回來的）與錯誤
    lists: HashMap<String, Result<Vec<history::Item>, String>>,
    /// 正在問清單的 AI 工具（不要同時開兩個）
    listing: BTreeSet<String>,
    /// 這次打開後刪掉的「來源/編號」：刪之前就在問的清單回來時，不要讓它又冒出來
    gone: BTreeSet<String>,
    cur: Cur,
    round: u64,
    /// 這是快速提問（點桌面寵物開的小視窗）
    quick: bool,
    /// 快速提問按了放大、但 AI 還在回答：視窗先藏起來，回答完再請聊天視窗重新讀，然後結束
    leaving: bool,
    /// 結束時不要打開聊天視窗（快速提問點到外面關掉的）
    quiet: bool,
    /// 上次跟桌面寵物說的：哪個來源在做什麼、什麼時候說的
    told: Option<(String, Act, Instant)>,
    /// 正在跑的對話（側欄轉圈圈）、上次看的時間、這個視窗自己登記的
    running: BTreeSet<String>,
    /// 也開在命令列的對話（兩邊的內容不會同步）
    open: BTreeSet<String>,
    open_seen: BTreeSet<String>,
    running_at: Instant,
    marked: Option<String>,
    /// 側欄上次的對話和名稱、上次檢查的時間、為了轉圈圈已經重新問過清單的
    names: BTreeSet<(String, String)>,
    synced_at: Instant,
    asked: BTreeSet<String>,
    /// 設定視窗換了玻璃效果，要重開
    restart: bool,
}

fn home() -> String {
    dirs::home_dir()
        .unwrap_or_default()
        .to_string_lossy()
        .into_owned()
}

/// 在 PATH（含使用者終端機的 PATH）和常見的安裝位置裡找指令
/// 使用者終端機裡的 PATH（找得到 npm 裝的工具）
pub fn claude_login_path() -> Option<String> {
    claude::login_path()
}

pub(crate) fn which(name: &str, path: Option<&str>) -> Option<PathBuf> {
    let p = path
        .map(String::from)
        .or_else(|| std::env::var("PATH").ok())
        .unwrap_or_default();
    let mut dirs: Vec<PathBuf> = std::env::split_paths(&p).collect();
    // 剛裝好、還沒重新登入時，PATH 裡可能還沒有
    if let Some(h) = dirs::home_dir() {
        dirs.push(h.join(".local/bin"));
    }
    if cfg!(windows) {
        if let Some(l) = dirs::data_local_dir() {
            dirs.push(l.join("agy").join("bin"));
        }
        if let Some(a) = dirs::data_dir() {
            dirs.push(a.join("npm"));
        }
    } else {
        dirs.extend(["/usr/local/bin".into(), "/opt/homebrew/bin".into()]);
    }
    // Windows：npm 裝的工具是 .cmd
    let names: Vec<String> = if cfg!(windows) && !name.contains('.') {
        vec![format!("{name}.exe"), format!("{name}.cmd")]
    } else {
        vec![name.to_owned()]
    };
    dirs.iter()
        .flat_map(|d| names.iter().map(move |n| d.join(n)))
        .find(|f| f.is_file())
}

/// 「這次對話都允許」記住的是什麼：一般工具記名稱；執行指令只記住同一個指令，不能一次放行全部
fn allow_key(tool: &str, input: &Value) -> String {
    match (tool, input["command"].as_str()) {
        ("Bash" | "PowerShell", c) => format!("{tool}\n{}", c.unwrap_or("")),
        _ => tool.to_owned(),
    }
}

/// 先前聊過的內容，給接不上舊對話的 AI 看；太長只留後面
fn transcript(msgs: &[Value]) -> String {
    const MAX: usize = 20_000;
    let t: Vec<String> = msgs
        .iter()
        .filter_map(|m| {
            let who = if m["role"] == "user" { "User" } else { "Assistant" };
            let t: Vec<&str> = m["parts"].as_array()?.iter().filter_map(|p| p["text"].as_str()).collect();
            (!t.is_empty()).then(|| format!("{who}: {}", t.join("\n")))
        })
        .collect();
    if t.is_empty() {
        return String::new();
    }
    let t = t.join("\n\n");
    let skip = t.chars().count().saturating_sub(MAX);
    let t: String = t.chars().skip(skip).collect();
    format!("Earlier messages in this conversation, for context only:\n\n{t}\n\n---\nThe new message follows.")
}

fn split_key(key: &str) -> (&str, &str) {
    key.split_once('/').unwrap_or(("local-claude", key))
}

/// 聊天畫面要的設定（深淺色、字大小、送出鍵、語音語言、快捷鍵）
fn ui_config() -> Value {
    let c = crate::config::Config::load().0;
    json!({
        "theme": c.chat_theme,
        "font": c.chat_font,
        "sendKey": c.send_key,
        "speechLang": c.speech_lang,
        "hotkey": if c.hotkey { c.hotkey_keys.clone() } else { String::new() },
        "bg": if c.chat_bg.is_empty() || !std::path::Path::new(&c.chat_bg).is_file() { Value::Null } else { json!(c.chat_bg) },
        "bgOpacity": c.chat_bg_opacity,
        "fontFamily": c.chat_font_family,
        "codeFont": c.chat_code_font,
        "fontWeight": c.chat_font_weight,
        "lineHeight": c.chat_line_height,
        "letterSpacing": c.chat_letter_spacing,
        "scheme": c.chat_scheme,
        "boldWeight": c.chat_bold_weight,
        "ligatures": c.chat_ligatures,
        "fallbackFont": c.chat_fallback_font,
        "codeScale": c.chat_code_scale,
        "width": c.chat_width,
        "para": c.chat_para,
        "bgFit": c.chat_bg_fit,
        "bgZoom": c.chat_bg_zoom,
        "bgX": c.chat_bg_x,
        "bgY": c.chat_bg_y,
        "bgBlur": c.chat_bg_blur,
        "pet": crate::config::components().0 && c.pet && c.chat_pet, // 桌面寵物關著時，聊天寵物也不顯示
        "petCorner": c.chat_pet_corner,
        "petSize": c.chat_pet_size,
        "lang": crate::i18n::Lang::pick(&c.lang).code(),
        "quickAutoClose": c.quick_autoclose,
        "quickPlace": c.quick_place,
        "quickAnim": c.quick_anim,
    })
}

/// 角落桌面寵物的動畫：照目前設定檔這個狀態用的人物，存一份到設定資料夾給畫面讀
fn pet_clip(state: &str) -> Option<String> {
    if !["idle", "working", "waiting", "happy", "sleeping"].contains(&state) {
        return None;
    }
    let c = crate::config::Config::load().0;
    let who = c.active().state(state).map_or(crate::config::GOKU, |s| s.character.as_str()).to_owned();
    let bytes = crate::library::source(&who, state).read()?;
    let dir = crate::config::dir().join("chat-pet");
    std::fs::create_dir_all(&dir).ok()?;
    let safe: String = who.chars().filter(|c| c.is_ascii_alphanumeric() || *c == '-' || *c == '_').collect();
    let f = dir.join(format!("{safe}-{state}.anim"));
    if std::fs::read(&f).ok().as_deref() != Some(bytes.as_slice()) {
        std::fs::write(&f, &bytes).ok()?;
    }
    Some(f.to_string_lossy().into_owned())
}

/// 設定視窗的「快速提問」用：最近的對話（本機的來源）和每個來源用過的資料夾
pub fn quick_list() -> Value {
    let p = prefs::Prefs::load();
    let path = claude::login_path();
    let mut items: Vec<(i64, Value)> = vec![];
    for s in all_sources(&p, path.as_deref()) {
        let list = match &s.backend {
            Backend::Claude(None) => history::root().map(|r| history::list(&r)).unwrap_or_default(),
            Backend::Claude(Some(_)) => continue, // 遠端的清單要連線才讀得到，這裡不等
            Backend::Acp(cmd) => with_theirs(&p, &s.id, cmd, store::listed(&s.id)),
            Backend::Api { .. } => store::list(&s.id),
        };
        let src_name = p.sources.get(&s.id).and_then(|c| c.name.clone()).unwrap_or(s.name.clone());
        for it in list.into_iter().take(40) {
            let key = format!("{}/{}", s.id, it.id);
            let title = p.titles.get(&key).cloned().unwrap_or(it.title);
            items.push((it.time, json!({"id": key, "title": title, "cwd": it.cwd, "source": src_name, "time": it.time})));
        }
    }
    items.sort_by_key(|x| std::cmp::Reverse(x.0));
    let sessions: Vec<Value> = items.into_iter().take(40).map(|x| x.1).collect();
    json!({"sessions": sessions, "recent": p.recent})
}

/// 設定視窗用：所有來源的資料（名稱、圖示、種類…）和預設模型等
pub fn describe() -> Value {
    let p = prefs::Prefs::load();
    let path = claude::login_path();
    let mut all = p.clone(); // 還沒啟用的也要列出來
    all.added.iter_mut().for_each(|a| a.off = false);
    let list: Vec<Value> = all_sources(&all, path.as_deref())
        .into_iter()
        .map(|s| {
            let custom = p.sources.get(&s.id).cloned().unwrap_or_default();
            let added = p.added.iter().find(|a| a.id == s.id);
            json!({
                "id": s.id,
                "name": custom.name.clone().unwrap_or(s.name.clone()),
                "defaultName": s.name,
                "symbol": s.symbol,
                "image": custom.icon,
                "removable": s.removable,
                "off": added.is_some_and(|a| a.off),
                "kind": added.map(|a| a.kind.clone()).unwrap_or_else(|| "builtin".into()),
                "detail": added.map(|a| match a.kind.as_str() {
                    "ssh" => if a.jump.is_empty() { a.host.clone() } else { format!("{}（經過 {}）", a.host, a.jump) },
                    "api" => format!("{} · {}", a.url, a.model),
                    _ => a.command.clone(),
                }).unwrap_or_default(),
            })
        })
        .collect();
    json!({"sources": list, "model": p.model, "effort": p.effort, "mode": p.mode})
}

/// Kumohane AI 存的對話＋AI 工具自己存的，新的在前面。
/// 用 Kumohane AI 聊的 AI 工具那邊也有一份：只留我們的（刪掉了也不會又從那邊冒出來）
fn with_theirs(p: &prefs::Prefs, source: &str, cmd: &str, theirs: Vec<history::Item>) -> Vec<history::Item> {
    let ours: BTreeSet<&str> = p
        .acp
        .iter()
        .filter(|(k, _)| split_key(k).0 == source)
        .map(|(_, sid)| sid.as_str())
        .collect();
    let mut v = store::list(source);
    v.extend(theirs.into_iter().filter(|i| !ours.contains(i.id.as_str())));
    v.sort_by_key(|i| std::cmp::Reverse(i.time));
    for i in &mut v {
        let id = p.acp.get(&format!("{source}/{}", i.id)).unwrap_or(&i.id);
        if let Some(t) = tools::name(cmd, id) {
            i.title = t;
        }
    }
    v
}

/// ACP 指令 → 可以執行的程式
fn acp_command(cmd: &str, path: Option<&str>) -> Result<Command, String> {
    let mut words = cmd.split_whitespace();
    let prog = words.next().ok_or("沒有指令")?;
    let mut c = Command::new(which(prog, path).unwrap_or_else(|| prog.into()));
    c.args(words);
    if let Some(p) = path {
        c.env("PATH", p);
    }
    Ok(c)
}

fn all_sources(prefs: &prefs::Prefs, path: Option<&str>) -> Vec<Source> {
    let mut v = vec![Source {
            id: "local-claude".into(),
            name: "本機 · Claude Code".into(),
            symbol: "logo:claude",
            backend: Backend::Claude(None),
            removable: false,
        }];
        let p = path;
        if which("agy", p).is_some() {
            v.push(Source {
                id: "local-agy".into(),
                name: "本機 · Antigravity".into(),
                symbol: "logo:antigravity",
                backend: Backend::Acp("agy acp".into()),
                removable: false,
            });
        }
        if which("copilot", p).is_some() {
            v.push(Source {
                id: "local-copilot".into(),
                name: "本機 · Copilot".into(),
                symbol: "logo:copilot",
                backend: Backend::Acp("copilot --acp --stdio".into()),
                removable: false,
            });
        }
        for a in prefs.added.iter().filter(|a| !a.off) {
            let backend = match a.kind.as_str() {
                "ssh" => Backend::Claude(Some(remote::Ssh {
                    host: a.host.clone(),
                    jump: (!a.jump.is_empty()).then(|| a.jump.clone()),
                })),
                "api" => Backend::Api {
                    url: a.url.clone(),
                    model: a.model.clone(),
                },
                "acp" => Backend::Acp(a.command.clone()),
                _ => continue,
            };
            let symbol = match a.kind.as_str() {
                "ssh" => "logo:claude",
                "api" => "globe",
                _ if a.command.contains("agy") => "logo:antigravity",
                _ if a.command.contains("copilot") => "logo:copilot",
                _ => "cpu",
            };
            v.push(Source {
                id: a.id.clone(),
                name: a.name.clone(),
                symbol,
                backend,
                removable: true,
            });
        }
        v
    }

impl Chat {
    fn sources(&self) -> Vec<Source> {
        all_sources(&self.prefs, self.path.as_deref())
    }

    fn source(&self, id: &str) -> Option<Source> {
        self.sources().into_iter().find(|s| s.id == id)
    }

    fn items(&self, s: &Source) -> (Vec<history::Item>, Option<String>) {
        match &s.backend {
            Backend::Claude(None) => (
                self.root.as_deref().map(history::list).unwrap_or_default(),
                None,
            ),
            Backend::Claude(Some(_)) => match self.lists.get(&s.id) {
                Some(Ok(v)) => (v.clone(), None),
                Some(Err(e)) => (vec![], Some(e.clone())),
                None => (vec![], Some("讀取中…".into())),
            },
            Backend::Acp(cmd) => {
                let (theirs, note) = match self.lists.get(&s.id) {
                    Some(Ok(v)) => (v.clone(), None),
                    r => {
                        let v = store::listed(&s.id);
                        let wait = (r.is_none() && v.is_empty()).then(|| "讀取中…".into());
                        (v, r.and_then(|r| r.clone().err()).or(wait))
                    }
                };
                (with_theirs(&self.prefs, &s.id, cmd, theirs), note)
            }
            Backend::Api { .. } => (store::list(&s.id), None),
        }
    }

    /// 側欄：每個來源一段
    fn sessions(&mut self) {
        let v = self.listing_json();
        self.ui.call("sessions", &v);
    }

    /// 別的地方改了名字、多了或少了對話：有變才重畫側欄
    fn sync(&mut self) {
        let old = std::mem::take(&mut self.names);
        let v = self.listing_json();
        if self.names != old {
            self.ui.call("sessions", &v);
        }
    }

    fn listing_json(&mut self) -> Value {
        let mut out = vec![];
        let mut names = BTreeSet::new();
        let over = self.prefs.titles.len();
        for s in self.sources() {
            let (items, error) = self.items(&s);
            let list: Vec<Value> = items
                .into_iter()
                .map(|it| {
                    let key = format!("{}/{}", s.id, it.id);
                    let mut v = json!(it);
                    let t = self.prefs.title(&key, &it.title);
                    if self.key().as_ref() == Some(&key) {
                        self.cur.title = t.clone();
                    }
                    names.insert((key.clone(), t.clone()));
                    v["title"] = json!(t);
                    v["pinned"] = json!(self.prefs.pinned.contains(&key));
                    v["id"] = json!(key);
                    v
                })
                .collect();
            let p = self.prefs.source(&s.id).clone();
            out.push(json!({
                "id": s.id,
                "name": p.name.unwrap_or(s.name),
                "symbol": s.symbol,
                "image": p.icon,
                "collapsed": p.collapsed,
                "recent": self.prefs.recent.get(&s.id).cloned().unwrap_or_default(),
                "removable": s.removable,
                "error": error,
                "sessions": list,
            }));
        }
        let cur = self
            .cur
            .id
            .as_ref()
            .map(|i| format!("{}/{i}", self.cur.source));
        self.names = names;
        if self.prefs.titles.len() != over {
            self.prefs.save();
        }
        json!({"sources": out, "current": cur})
    }

    /// 把 AI 工具那邊的名稱也改掉；改不了的（別的 ACP 工具、連不上的遠端）只有 Kumohane AI 看得到
    fn rename_theirs(&self, key: &str, title: &str) {
        let (sid, raw) = split_key(key);
        match self.source(sid).map(|s| s.backend) {
            Some(Backend::Claude(None)) => {
                if let Some(f) = self.root.as_deref().and_then(|r| history::find(r, raw)) {
                    history::rename(&f, title);
                }
            }
            Some(Backend::Claude(Some(ssh))) => {
                let (id, t) = (raw.to_owned(), title.to_owned());
                thread::spawn(move || ssh.rename(&id, &t));
            }
            Some(Backend::Acp(cmd)) => {
                tools::rename(&cmd, self.prefs.acp.get(key).map_or(raw, |t| t), title);
            }
            _ => {}
        }
    }

    /// 背景讀遠端和其他 AI 工具的清單（慢也不會卡住畫面）
    fn refresh(&mut self) {
        for s in self.sources() {
            self.refresh_one(s);
        }
    }

    fn refresh_one(&mut self, s: Source) {
        {
            let tx = self.tx.clone();
            match s.backend {
                Backend::Claude(Some(ssh)) => {
                    thread::spawn(move || {
                        let _ = tx.send(Event::Listed(s.id, ssh.list()));
                    });
                }
                // 快速提問沒有側欄，用上次記下的就好，不要每次打開都啟動這些工具
                Backend::Acp(cmd) if !self.quick && self.listing.insert(s.id.clone()) => {
                    let c = acp_command(&cmd, self.path.as_deref());
                    thread::spawn(move || {
                        let r = c.and_then(|mut c| {
                            c.current_dir(home());
                            acp::list(c)
                        });
                        if let Ok(v) = &r {
                            store::set_listed(&s.id, v);
                        }
                        let _ = tx.send(Event::Listed(s.id, r));
                    });
                }
                _ => {}
            }
        }
    }

    /// 刪掉的對話從 AI 工具的清單（和記下來的那份）拿掉
    fn drop_gone(&mut self, sid: &str) {
        let mut v = match self.lists.get(sid) {
            Some(Ok(v)) => v.clone(),
            _ => store::listed(sid),
        };
        let n = v.len();
        v.retain(|i| !self.gone.contains(&format!("{sid}/{}", i.id)));
        if v.len() < n {
            store::set_listed(sid, &v);
            if let Some(Ok(l)) = self.lists.get_mut(sid) {
                *l = v;
            }
        }
    }

    /// 目前的來源不見了：回到本機 Claude Code 的空白對話
    fn reset_source(&mut self) {
        self.stop();
        self.cur = Cur::new("local-claude", home());
        self.ui.call("history", &json!({"id": null, "cwd": self.cur.cwd, "source": "local-claude", "messages": []}));
    }

    /// 跟自己加的來源聊天時，告訴桌面寵物現在在做什麼（內建的 Claude Code 等有自己的通知，不用重複說）
    fn tell_pet(&mut self) {
        let id = &self.cur.source;
        let act = if !self.cur.answering || !self.prefs.added.iter().any(|a| &a.id == id) {
            None
        } else if !self.asks.is_empty() {
            Some(Act::Ask)
        } else if self.cur.live.last().is_some_and(|p| p["type"] == "tool" && p["ok"].is_null()) {
            Some(Act::Tool)
        } else {
            Some(Act::Think)
        };
        match (act, &self.told) {
            // 沒變就偶爾再寫一次，太久沒更新會被當成中斷
            (Some(a), Some((s, b, t))) if a == *b && s == id && t.elapsed().as_secs() < 60 => {}
            (Some(a), _) => {
                sessions::set_chat(id, Some(a));
                self.told = Some((id.clone(), a, Instant::now()));
            }
            (None, Some((s, ..))) => {
                sessions::set_chat(s, Some(Act::Done));
                self.told = None;
            }
            (None, None) => {}
        }
    }

    /// 哪些對話正在跑：有變才告訴畫面，最多每秒看一次
    fn tell_running(&mut self) {
        let own = self.key().filter(|_| self.cur.answering);
        if own != self.marked {
            running::mark(own.as_deref());
            self.marked = own;
        } else if self.running_at.elapsed().as_millis() < 900 {
            return;
        }
        self.running_at = Instant::now();
        let (mut now, mut open, mut live) = running::all(self.root.as_deref());
        // 用 Kumohane AI 聊過的，側欄是我們的編號
        for (ours, t) in &self.prefs.acp {
            let sid = split_key(ours).0;
            if now.remove(&format!("{sid}/{t}")) {
                now.insert(ours.clone());
            }
            if let Some(l) = live.iter_mut().find(|l| l.key == format!("{sid}/{t}")) {
                l.key = ours.clone();
            }
        }
        let held = self.key().filter(|_| matches!(self.cur.run, Some(Runner::Acp(_))));
        live.retain(|l| running::elsewhere(l, held.as_deref(), &self.open));
        // 我們自己剛關掉的那個可能還沒完全結束：連續兩次都看到才算
        let seen: BTreeSet<String> = live.into_iter().map(|l| l.key).collect();
        open.extend(seen.intersection(&self.open_seen).cloned());
        self.open_seen = seen;
        if open != self.open {
            self.ui.call("open", &json!(open));
            self.open = open;
        }
        if !self.quick {
            // 終端機裡剛開的新對話，清單上還沒有：重新問一次那個工具
            for k in &now {
                let sid = split_key(k).0;
                if !self.names.iter().any(|(n, _)| n == k)
                    && let Some(s) = self.source(sid).filter(|s| matches!(s.backend, Backend::Acp(_)))
                    && !self.listing.contains(sid)
                    && self.asked.insert(k.clone())
                {
                    self.refresh_one(s);
                }
            }
            if self.synced_at.elapsed().as_secs() >= 5 {
                self.synced_at = Instant::now();
                self.sync();
            }
        }
        if now != self.running {
            self.ui.call("running", &json!(now));
            self.running = now;
        }
    }

    /// 停掉或出錯：人物不用慶祝，直接當作沒在跑
    fn untell_pet(&mut self) {
        if let Some((s, ..)) = self.told.take() {
            sessions::set_chat(&s, None);
        }
    }

    fn stop(&mut self) {
        self.untell_pet();
        // 正在產生的回覆先存起來
        self.flush_live();
        if self.cur.answering {
            match &mut self.cur.run {
                Some(Runner::Claude(r)) => r.kill_tree(),
                Some(Runner::Acp(a)) => a.kill_tree(),
                _ => {}
            }
        }
        self.cur.run = None; // 關掉程式
        self.cur.answering = false;
        self.cur.stale = false;
        for (_, p) in std::mem::take(&mut self.asks) {
            if let Pending::Mcp(a) = p {
                a.answer(false);
            }
        }
    }

    /// 換了模型、思考或權限。正在回答時不中斷：權限馬上套用，其他的下一句話才用
    fn new_opts(&mut self) {
        self.ui.call("opts", &self.opts_json());
        if !self.cur.answering {
            return self.stop(); // 下一句話用新設定重新啟動（會接著同一段對話）
        }
        self.cur.stale = true;
        if let Some(Runner::Claude(r)) = &mut self.cur.run {
            r.set_mode(self.prefs.mode.as_deref().unwrap_or("default"));
        }
        self.ui.call("toast", &json!("已經改好，不會中斷這次的回答；最晚從下一句話開始套用"));
    }

    fn opts_json(&self) -> Value {
        json!({"windows": self.prefs.windows, "model": self.prefs.model, "effort": self.prefs.effort, "mode": self.prefs.mode, "commands": self.prefs.commands})
    }

    fn opts(&self) -> claude::Opts {
        let p = &self.prefs;
        claude::Opts {
            model: p.model.clone(),
            effort: p.effort.clone(),
            mode: p.mode.clone(),
            // 「略過權限」時不接手權限詢問
            mcp: if p.mode.as_deref() == Some("bypassPermissions") {
                None
            } else {
                self.gate.as_ref().and_then(approve::Gate::mcp_config)
            },
        }
    }

    /// 自己存紀錄的來源：把這一輪的回覆存檔
    fn flush_live(&mut self) {
        if self.cur.live.is_empty() {
            return;
        }
        let parts = std::mem::take(&mut self.cur.live);
        self.cur
            .msgs
            .push(json!({"role": "assistant", "parts": parts}));
        self.save_log();
    }

    fn save_log(&mut self) {
        let Some(src) = self.source(&self.cur.source) else {
            return;
        };
        let Some(id) = self.cur.id.clone() else {
            return;
        };
        if !src.stored() || self.cur.theirs {
            return;
        }
        // 聊天視窗和快速提問可能同時開著同一段：先把對方加的接進來，不要蓋掉
        // ponytail: 兩邊在同一瞬間存檔還是會少一則，真的遇到再加鎖
        let more = store::load(&src.id, &id).and_then(|l| store::merge(&l.messages, &self.cur.msgs, self.cur.saved));
        let changed = more.is_some();
        let log_len = more.as_ref().map_or(0, |m| m.len() - self.cur.msgs.len().saturating_sub(self.cur.saved));
        if let Some(m) = more {
            self.cur.msgs = m;
        }
        let log = store::Log {
            title: self.cur.title.clone(),
            cwd: self.cur.cwd.clone(),
            time: store::now(),
            messages: self.cur.msgs.clone(),
        };
        // 沒存成功就不能算存過，不然下次會蓋掉別的視窗加的
        if store::save(&src.id, &id, &log) {
            self.cur.saved = self.cur.msgs.len();
        } else if changed {
            self.cur.saved = log_len;
        }
        if changed {
            self.show_history();
        }
    }

    fn ask(&mut self, tool: String, input: Value, p: Pending) {
        #[cfg(debug_assertions)]
        if let Ok(v) = std::env::var("KINTOUN_CHAT_AUTO") {
            // 開發用：KINTOUN_CHAT_AUTO=allow|deny 自動回答（測試權限詢問有沒有接通）
            eprintln!("auto-{v} {tool}");
            self.reply(p, if v == "allow" { "allow" } else { "deny" });
            return;
        }
        if self.allowed.contains(&allow_key(&tool, &input)) {
            return self.reply(p, "always");
        }
        // 快速提問已經收起來（點到外面或按了放大），AI 還在跑卻要問權限：把視窗叫回來讓使用者回答，
        // 不然 AI 會一直等、程式也結束不了
        if self.leaving {
            self.leaving = false;
            self.quiet = false;
            self.ui.call("reshow", &json!(null));
        }
        self.ask_id += 1;
        let id = self.ask_id;
        self.ui.call(
            "ev",
            &json!({"kind": "ask", "id": id, "tool": tool, "input": input}),
        );
        self.asks.insert(id, p);
    }

    fn reply(&mut self, p: Pending, choice: &str) {
        match p {
            Pending::Mcp(a) => a.answer(choice != "deny"),
            Pending::Acp {
                rpc,
                allow,
                always,
                reject,
            } => {
                let opt = match choice {
                    "always" => always.or(allow),
                    "allow" => allow,
                    _ => reject,
                };
                if let Some(Runner::Acp(a)) = &self.cur.run {
                    a.respond(&rpc, opt.as_deref());
                }
            }
        }
    }

    fn handle(&mut self, e: Event) -> bool {
        match e {
            Event::Ui(None) => return false,
            Event::Ui(Some(c)) => self.cmd(c),
            Event::Ai(
                g,
                claude::Ev::AcpAsk {
                    rpc,
                    tool,
                    input,
                    allow,
                    always,
                    reject,
                },
            ) if g == self.cur.round => {
                self.ask(
                    tool,
                    input,
                    Pending::Acp {
                        rpc,
                        allow,
                        always,
                        reject,
                    },
                );
            }
            Event::Ai(g, claude::Ev::History(mut h)) if g == self.cur.round => {
                if !self.cur.loaded {
                    self.cur.loaded = true;
                    h.append(&mut self.cur.msgs); // 還沒讀完就先送出的那句排在後面
                    self.cur.msgs = h;
                    self.show_history();
                }
                // 只是打開來看：不要讓 AI 工具一直開著，要接著聊時再啟動
                if !self.cur.answering {
                    self.cur.run = None;
                    self.cur.round = 0;
                }
            }
            Event::Ai(g, claude::Ev::Note(t)) if g == self.cur.round => self.ui.call("toast", &json!(t)),
            Event::Ai(g, claude::Ev::Windows(w)) if g == self.cur.round => {
                if w.iter().any(|(m, n)| self.prefs.windows.get(m) != Some(n)) {
                    self.fresh();
                    self.prefs.windows.extend(w);
                    self.prefs.save();
                    self.ui.call("opts", &self.opts_json());
                }
            }
            Event::Ai(g, ev) if g == self.cur.round => {
                // AI 還沒回答完就結束了：把原因說出來，不要只是停在那裡
                let ev = match ev {
                    claude::Ev::Exited(e) if self.cur.answering => {
                        self.cur.run = None;
                        claude::Ev::Done { cost: 0.0, error: Some(e.unwrap_or_else(|| "AI 沒有回答完就結束了".into())) }
                    }
                    e => e,
                };
                acp::record(&mut self.cur.live, &ev);
                match &ev {
                    claude::Ev::Session(id) => {
                        let stored = self.source(&self.cur.source).is_some_and(|s| s.stored());
                        if self.cur.theirs {
                            // 編號本來就是 AI 工具的
                        } else if stored {
                            // 紀錄檔用我們自己的編號；AI 的 session 編號記下來，下次接著聊
                            self.fresh();
                            if let Some(our) = &self.cur.id {
                                self.prefs
                                    .acp
                                    .insert(format!("{}/{our}", self.cur.source), id.clone());
                                self.prefs.save();
                            }
                        } else {
                            let new = self.cur.id.is_none();
                            self.cur.id = Some(id.clone());
                            if new {
                                self.sessions();
                            }
                        }
                        let key = self
                            .cur
                            .id
                            .as_ref()
                            .map(|i| format!("{}/{i}", self.cur.source));
                        self.ui.call("ev", &json!({"kind": "session", "id": key}));
                        return true;
                    }
                    claude::Ev::Done { error, .. } => {
                        self.flush_live();
                        if self.cur.theirs {
                            if error.is_some() {
                                self.cur.run = None; // 下一句重新接，不要卡在接不上的那次
                            }
                            // 排到最上面，不用再問一次清單
                            if let Some(Ok(v)) = self.lists.get_mut(&self.cur.source)
                                && let Some(i) = v.iter_mut().find(|i| Some(&i.id) == self.cur.id.as_ref())
                            {
                                i.time = store::now();
                            }
                        }
                        if matches!(
                            self.source(&self.cur.source).map(|s| s.backend),
                            Some(Backend::Claude(Some(_)))
                        ) {
                            self.refresh();
                        }
                        self.sessions();
                        if matches!(self.cur.run, Some(Runner::Api(_))) {
                            self.cur.run = None;
                        }
                    }
                    claude::Ev::Init { commands, .. }
                        if !commands.is_empty() && commands != &self.prefs.commands =>
                    {
                        if matches!(
                            self.source(&self.cur.source).map(|s| s.backend),
                            Some(Backend::Claude(_))
                        ) {
                            self.fresh();
                            self.prefs.commands = commands.clone();
                            self.prefs.save();
                        }
                    }
                    claude::Ev::Exited(_) => {
                        self.flush_live();
                        self.cur.run = None;
                    }
                    _ => {}
                }
                if matches!(ev, claude::Ev::Done { .. } | claude::Ev::Exited(_)) {
                    if self.cur.answering && !matches!(ev, claude::Ev::Done { error: None, .. }) {
                        self.untell_pet();
                    }
                    self.cur.answering = false;
                    if std::mem::take(&mut self.cur.stale) {
                        self.cur.run = None; // 下一句話用新設定重新啟動
                    }
                }
                if self.leaving && matches!(ev, claude::Ev::Done { .. } | claude::Ev::Exited(_)) {
                    if let Some(k) = self.key().filter(|_| !self.quiet) {
                        open_in_chat(&k);
                    }
                    return false;
                }
                self.ui.call("ev", &ev.to_json());
            }
            Event::Ai(..) => {}
            Event::Ask(a) => {
                let (tool, input) = (a.tool.clone(), a.input.clone());
                self.ask(tool, input, Pending::Mcp(a));
            }
            Event::Listed(id, r) => {
                self.listing.remove(&id);
                self.lists.insert(id.clone(), r);
                self.drop_gone(&id);
                self.sessions();
            }
            Event::Git(v) => self.ui.call("git", &v),
            Event::OpenKey(k) => {
                self.ui.call("focus", &json!(null));
                self.open(&k);
            }
            Event::Restart => self.restart = true,
            Event::Focus(mini) => {
                self.ui.call("focus", &json!(null));
                if mini {
                    let c = crate::config::Config::load().0;
                    self.ui.call("compact", &json!({"w": c.chat_mini_w, "h": c.chat_mini_h}));
                }
            }
            Event::Loaded(source, id, msgs) => {
                if self.cur.source == source
                    && self.cur.id.as_deref() == Some(id.as_str())
                    && self.cur.msgs.is_empty()
                {
                    self.cur.msgs = msgs;
                    self.show_history();
                }
            }
        }
        true
    }

    fn show_history(&mut self) {
        let start = self.cur.msgs.len().saturating_sub(PAGE);
        let page = self.cur.msgs[start..].to_vec();
        let key = self
            .cur
            .id
            .as_ref()
            .map(|i| format!("{}/{i}", self.cur.source));
        let kind = self
            .source(&self.cur.source)
            .map(|s| s.name)
            .unwrap_or_default();
        self.ui.call(
            "history",
            &json!({"id": key, "item": {"title": self.cur.title, "cwd": self.cur.cwd}, "start": start, "messages": page, "source": self.cur.source, "sourceName": kind,
                "busy": self.cur.answering, "loading": self.cur.theirs && !self.cur.loaded}),
        );
    }

    fn start_run(&mut self) -> Result<(), String> {
        let src = self.source(&self.cur.source).ok_or("找不到這個來源")?;
        self.round += 1;
        let (g, tx) = (self.round, self.tx.clone());
        let got = move |e| {
            let _ = tx.send(Event::Ai(g, e));
        };
        let run = match &src.backend {
            Backend::Claude(None) => {
                let cwd = PathBuf::from(&self.cur.cwd);
                let cwd = if cwd.is_dir() {
                    cwd
                } else {
                    dirs::home_dir().unwrap_or_default()
                };
                Runner::Claude(
                    claude::Run::start(
                        &cwd,
                        self.cur.id.as_deref(),
                        self.path.as_deref(),
                        &self.opts(),
                        got,
                    )
                    .map_err(|e| e.to_string())?,
                )
            }
            Backend::Claude(Some(ssh)) => {
                let c = ssh.command(
                    &self.cur.cwd,
                    self.cur.id.as_deref(),
                    &self.opts(),
                    self.gate.as_ref(),
                );
                Runner::Claude(claude::Run::spawn(c, got).map_err(|e| e.to_string())?)
            }
            Backend::Acp(cmd) => {
                let mut c = acp_command(cmd, self.path.as_deref())?;
                let cwd = if PathBuf::from(&self.cur.cwd).is_dir() {
                    self.cur.cwd.clone()
                } else {
                    home()
                };
                c.current_dir(&cwd);
                // 接續：用上次記下的 ACP session 編號；AI 工具自己存的對話，編號就是它的
                let theirs = self.cur.theirs;
                // 剛送出的那句不算先前的內容
                let old = self.cur.msgs.len().saturating_sub(1);
                let before = if theirs { String::new() } else { transcript(&self.cur.msgs[..old]) };
                let resume = self.cur.id.as_ref().and_then(|id| {
                    if theirs {
                        Some(id.clone())
                    } else {
                        self.prefs.acp.get(&format!("{}/{id}", src.id)).cloned()
                    }
                });
                Runner::Acp(
                    acp::Acp::start(c, &cwd, resume.as_deref(), theirs, before, got).map_err(|e| e.to_string())?,
                )
            }
            Backend::Api { .. } => return Ok(()), // 每一句話各自送出
        };
        self.cur.run = Some(run);
        self.cur.round = g;
        Ok(())
    }

    /// 目前對話的編號（來源/編號）；還沒開始的新對話是 None
    fn key(&self) -> Option<String> {
        self.cur.id.as_ref().map(|i| format!("{}/{i}", self.cur.source))
    }

    /// 快速提問一打開：照設定接著某段對話，或在某個 AI＋資料夾開新的
    fn quick_target(&mut self) {
        let c = crate::config::Config::load().0;
        if c.quick_target == "session" && !c.quick_session.is_empty() {
            self.open(&c.quick_session);
            if self.key().as_deref() == Some(c.quick_session.as_str()) {
                return;
            }
        }
        let some = |v: String| if v.is_empty() { None } else { Some(v) };
        self.cmd(Cmd::New { source: some(c.quick_source), cwd: some(c.quick_cwd) });
    }

    fn send(&mut self, text: String, files: Vec<String>) {
        let Some(src) = self.source(&self.cur.source) else {
            return;
        };
        // 上一個回覆還沒完就又送出（自己存紀錄的來源）：先把半段回覆存在新問題前面、停掉舊的，不然兩段回覆會黏在一起
        if src.stored() && !self.cur.live.is_empty() {
            self.flush_live();
            if matches!(self.cur.run, Some(Runner::Api(_))) {
                self.cur.run = None;
            }
        }
        let local = matches!(src.backend, Backend::Claude(None) | Backend::Acp(_));
        // 專案資料夾不見了：停下來，不能跑到家目錄去改檔案
        if local && !self.cur.cwd.is_empty() && !std::path::Path::new(&self.cur.cwd).is_dir() {
            let e = format!("找不到專案資料夾：{}", self.cur.cwd);
            self.ui.call("ev", &json!({"kind": "done", "error": e}));
            return;
        }
        self.cur.answering = true;
        let (text, blocks, lost) = claude::attach(&files, &text, local);
        if !lost.is_empty() {
            self.ui.call("toast", &json!(format!("這個 AI 讀不到這些檔案：{}", lost.join(", "))));
        }
        let (sid, cwd) = (self.cur.source.clone(), self.cur.cwd.clone());
        self.prefs.used(&sid, &cwd);
        self.prefs.save();
        if src.stored() {
            if self.cur.id.is_none() {
                self.cur.id = Some(store::new_id());
                self.cur.title = text.lines().next().unwrap_or("").chars().take(80).collect();
            }
            let mut parts = blocks.clone();
            parts.push(json!({"type": "text", "text": text}));
            self.cur.msgs.push(json!({"role": "user", "parts": parts}));
            self.save_log();
            self.sessions();
        }
        if let Backend::Api { url, model } = &src.backend {
            self.round += 1;
            let (g, tx) = (self.round, self.tx.clone());
            let history = &self.cur.msgs[..self.cur.msgs.len().saturating_sub(1)];
            let msgs = api::messages(history, &text, &blocks);
            let call = api::start(url, model, api::key(&src.id), msgs, move |e| {
                let _ = tx.send(Event::Ai(g, e));
            });
            self.cur.run = Some(Runner::Api(call));
            self.cur.round = g;
            if let Some(id) = &self.cur.id {
                self.ui.call(
                    "ev",
                    &json!({"kind": "session", "id": format!("{}/{id}", src.id)}),
                );
            }
            return;
        }
        if self.cur.run.is_none()
            && let Err(e) = self.start_run()
        {
            self.cur.answering = false;
            self.ui.call("ev", &json!({"kind": "done", "error": e}));
            return;
        }
        let r = match &mut self.cur.run {
            Some(Runner::Claude(r)) => r.send(&text, blocks).map_err(|e| e.to_string()),
            Some(Runner::Acp(a)) => {
                a.send(&text, blocks);
                Ok(())
            }
            _ => Err("沒有在跑".into()),
        };
        if let Err(e) = r {
            self.cur.run = None;
            self.cur.answering = false;
            self.ui.call("ev", &json!({"kind": "done", "error": e}));
        }
    }

    fn open(&mut self, key: &str) {
        let (sid, id) = split_key(key);
        let Some(src) = self.source(sid) else { return };
        self.stop();
        self.allowed.clear();
        let title = self.prefs.titles.get(key).cloned();
        match &src.backend {
            Backend::Claude(None) => {
                let Some(file) = self.root.as_deref().and_then(|r| history::find(r, id)) else {
                    return;
                };
                let item = history::summarize(&file);
                self.cur = Cur::new(
                    sid,
                    item.as_ref().map(|i| i.cwd.clone()).unwrap_or_default(),
                );
                self.cur.title = title.or(item.map(|i| i.title)).unwrap_or_default();
                self.cur.msgs = history::load(&file);
            }
            Backend::Claude(Some(ssh)) => {
                let item = self
                    .lists
                    .get(sid)
                    .and_then(|l| l.as_ref().ok())
                    .and_then(|l| l.iter().find(|i| i.id == id).cloned());
                self.cur = Cur::new(
                    sid,
                    item.as_ref().map(|i| i.cwd.clone()).unwrap_or_default(),
                );
                self.cur.title = title.or(item.map(|i| i.title)).unwrap_or_default();
                let (ssh, tx, s, i) = (ssh.clone(), self.tx.clone(), sid.to_owned(), id.to_owned());
                thread::spawn(move || {
                    let m = ssh.load(&i);
                    let _ = tx.send(Event::Loaded(s, i, m));
                });
            }
            _ => match store::load(sid, id) {
                None if matches!(src.backend, Backend::Acp(_)) => {
                    let list = match self.lists.get(sid) {
                        Some(Ok(v)) => v.clone(),
                        _ => store::listed(sid),
                    };
                    let item = list.into_iter().find(|i| i.id == id);
                    self.cur = Cur::new(sid, item.as_ref().map(|i| i.cwd.clone()).unwrap_or_default());
                    self.cur.title = title.or(item.map(|i| i.title)).unwrap_or_default();
                    self.cur.theirs = true;
                }
                log => {
                    let log = log.unwrap_or_default();
                    self.cur = Cur::new(sid, log.cwd);
                    self.cur.title = title.unwrap_or(log.title);
                    self.cur.saved = log.messages.len();
                    self.cur.msgs = log.messages;
                }
            },
        }
        self.cur.id = Some(id.to_owned());
        self.show_history();
        if self.cur.theirs
            && let Err(e) = self.start_run()
        {
            self.ui.call("ev", &json!({"kind": "done", "error": e}));
        }
    }

    /// 別的視窗剛改過 chat.json（還沒被每秒的檢查看到）：先讀新的，免得等一下存檔把它蓋掉
    fn fresh(&mut self) {
        let disk = std::fs::read(prefs::Prefs::file()).unwrap_or_default();
        if !disk.is_empty() && disk != serde_json::to_vec_pretty(&self.prefs).unwrap_or_default() {
            self.take_prefs();
        }
    }

    /// 換成硬碟上的設定。目前的來源在新設定裡不見了：先用舊的設定把回答到一半的存起來
    fn take_prefs(&mut self) {
        let old = std::mem::replace(&mut self.prefs, prefs::Prefs::load());
        if self.source(&self.cur.source).is_none() {
            let new = std::mem::replace(&mut self.prefs, old);
            self.flush_live();
            self.prefs = new;
        }
    }

    fn cmd(&mut self, c: Cmd) {
        self.fresh();
        match c {
            Cmd::Ready => {
                self.ui.call("config", &ui_config());
                self.ui.call("opts", &self.opts_json());
                self.ui.call(
                    "init",
                    &json!({"claude": claude::bin().is_some(), "home": home()}),
                );
                self.sessions();
                self.refresh();
                if self.quick {
                    self.quick_target();
                    return;
                }
                // 開發用：KINTOUN_CHAT_CWD=資料夾 在那裡開新對話（不送訊息）
                if let Ok(d) = std::env::var("KINTOUN_CHAT_CWD") {
                    self.cur = Cur::new("local-claude", d.clone());
                    self.ui.call(
                        "history",
                        &json!({"id": null, "cwd": d, "source": "local-claude", "messages": []}),
                    );
                }
                // 開發用：KINTOUN_CHAT_OPEN=編號 直接打開那個對話
                if let Ok(id) = std::env::var("KINTOUN_CHAT_OPEN") {
                    self.open(&id);
                }
                // 開發用：KINTOUN_CHAT_TEST="[來源|]資料夾|訊息" 在那個資料夾開新對話並送出
                if let Ok(t) = std::env::var("KINTOUN_CHAT_TEST") {
                    let parts: Vec<&str> = t.splitn(3, '|').collect();
                    let (src, dir, text) = match parts[..] {
                        [s, d, t] => (s, d, t),
                        [d, t] => ("local-claude", d, t),
                        _ => return,
                    };
                    self.cur = Cur::new(src, dir.into());
                    self.ui.call("history", &json!({"id": null, "cwd": dir, "source": src, "messages": [{"role": "user", "parts": [{"type": "text", "text": text}]}]}));
                    self.send(text.into(), vec![]);
                }
            }
            Cmd::Open { id } => self.open(&id),
            Cmd::Expand => match self.key() {
                // 還沒開始的新對話：直接打開聊天視窗
                None => {
                    open_chat_window(None);
                    let _ = self.tx.send(Event::Ui(None));
                }
                Some(k) if self.cur.answering => {
                    open_in_chat(&k);
                    self.ui.call("hide", &json!(null));
                    self.leaving = true;
                }
                Some(k) => {
                    open_in_chat(&k);
                    let _ = self.tx.send(Event::Ui(None));
                }
            },
            Cmd::Dismiss => {
                if self.cur.answering {
                    self.ui.call("hide", &json!(null));
                    self.leaving = true;
                    self.quiet = true;
                } else {
                    let _ = self.tx.send(Event::Ui(None));
                }
            }
            Cmd::Clip => {
                let files = clip_files();
                self.ui.call("clipFiles", &json!(files));
            }
            Cmd::ClipHas => {
                self.ui.call("clipHas", &json!(clip_has_files()));
            }
            Cmd::Older { before } => {
                let end = before.min(self.cur.msgs.len());
                let start = end.saturating_sub(PAGE);
                let page = self.cur.msgs[start..end].to_vec();
                let key = self
                    .cur
                    .id
                    .as_ref()
                    .map(|i| format!("{}/{i}", self.cur.source));
                self.ui.call(
                    "older",
                    &json!({"id": key, "start": start, "messages": page}),
                );
            }
            Cmd::Find { q } => {
                let low = q.to_lowercase();
                let hits: Vec<&Value> = if low.trim().is_empty() {
                    vec![]
                } else {
                    self.cur
                        .msgs
                        .iter()
                        .filter(|m| {
                            m["parts"].as_array().is_some_and(|ps| {
                                ps.iter().any(|p| {
                                    p["text"].as_str().is_some_and(|t| t.to_lowercase().contains(&low))
                                })
                            })
                        })
                        .take(200)
                        .collect()
                };
                self.ui.call("found", &json!({"q": q, "messages": hits}));
            }
            Cmd::Window { id } => {
                if let Ok(me) = std::env::current_exe() {
                    let _ = std::process::Command::new(me)
                        .args(["--chat", "window"])
                        .env("KINTOUN_CHAT_OPEN", id)
                        .spawn();
                }
            }
            Cmd::Pin { id, on } => {
                self.prefs.pinned.retain(|x| x != &id);
                if on {
                    self.prefs.pinned.insert(0, id);
                }
                self.prefs.save();
                self.sessions();
            }
            Cmd::Retitle { id, title } => {
                let t = title.split_whitespace().collect::<Vec<_>>().join(" ");
                let t: String = t.chars().take(120).collect();
                let (sid, raw) = split_key(&id);
                if self.cur.source == sid && self.cur.id.as_deref() == Some(raw) {
                    self.cur.title = t.clone();
                    self.save_log();
                }
                self.prefs.titles_over.remove(&id);
                if t.is_empty() {
                    self.prefs.titles.remove(&id);
                } else {
                    self.rename_theirs(&id, &t);
                    self.prefs.titles.insert(id, t);
                }
                self.prefs.save();
                self.sessions();
            }
            Cmd::Delete { id } => {
                let (sid, raw) = split_key(&id);
                let Some(src) = self.source(sid) else { return };
                if self.cur.source == sid && self.cur.id.as_deref() == Some(raw) {
                    self.stop();
                    self.cur = Cur::new(sid, self.cur.cwd.clone());
                    self.ui.call(
                        "history",
                        &json!({"id": null, "cwd": self.cur.cwd, "source": sid, "messages": []}),
                    );
                }
                let ok = match &src.backend {
                    // 移到垃圾桶，不直接刪
                    Backend::Claude(None) => self
                        .root
                        .as_deref()
                        .and_then(|r| history::find(r, raw))
                        .is_some_and(|f| store::to_bin(&f)),
                    Backend::Claude(Some(_)) => {
                        self.ui
                            .call("toast", &json!("遠端的對話請在那台主機上刪除"));
                        false
                    }
                    Backend::Acp(cmd) => {
                        // 用 Kumohane AI 聊的：我們一份、工具一份，兩份都刪；在工具裡聊的只有工具那份
                        let ours = store::load(sid, raw).is_some();
                        let theirs = if ours { self.prefs.acp.get(&id).cloned() } else { Some(raw.to_owned()) };
                        let done = theirs.and_then(|t| {
                            let r = tools::remove(cmd, &t);
                            if r == Some(true) {
                                self.gone.insert(format!("{sid}/{t}"));
                            }
                            r
                        });
                        self.drop_gone(sid);
                        if ours {
                            store::remove(sid, raw)
                        } else {
                            match done {
                                Some(true) => {}
                                Some(false) => self.ui.call("toast", &json!("刪不掉，這段對話可能正在別的地方打開")),
                                None => self.ui.call("toast", &json!("這段對話是 AI 工具自己存的，請在那個工具裡刪除")),
                            }
                            done == Some(true)
                        }
                    }
                    _ => store::remove(sid, raw),
                };
                if ok {
                    self.prefs.pinned.retain(|x| x != &id);
                    self.prefs.titles.remove(&id);
                    self.prefs.titles_over.remove(&id);
                    self.prefs.save();
                }
                self.sessions();
            }
            Cmd::New { source, cwd: want } => {
                self.stop();
                self.allowed.clear();
                let sid = source
                    .filter(|s| self.source(s).is_some())
                    .unwrap_or_else(|| self.cur.source.clone());
                let remote = matches!(
                    self.source(&sid).map(|s| s.backend),
                    Some(Backend::Claude(Some(_)))
                );
                let want = want.filter(|w| !w.is_empty() && (remote || PathBuf::from(w).is_dir()));
                let last = self
                    .prefs
                    .recent
                    .get(&sid)
                    .and_then(|v| v.iter().find(|d| remote || PathBuf::from(d).is_dir()).cloned());
                let cwd = if let Some(w) = want {
                    w
                } else if let Some(l) = last {
                    l
                } else if sid == self.cur.source
                    && (remote || PathBuf::from(&self.cur.cwd).is_dir())
                {
                    self.cur.cwd.clone()
                } else if remote {
                    String::new()
                } else {
                    home()
                };
                self.cur = Cur::new(&sid, cwd);
                let name = self.source(&sid).map(|s| s.name).unwrap_or_default();
                self.ui.call("history", &json!({"id": null, "cwd": self.cur.cwd, "source": sid, "sourceName": name, "messages": []}));
                self.sessions();
            }
            Cmd::Opts {
                model,
                effort,
                mode,
            } => {
                let ok = |v: &Option<String>, list: &[&str]| {
                    v.clone().filter(|x| list.contains(&x.as_str()))
                };
                self.prefs.model = model.filter(|m| {
                    !m.is_empty()
                        && m.len() < 60
                        && m.chars()
                            .all(|c| c.is_ascii_alphanumeric() || "-._[]".contains(c))
                });
                self.prefs.effort = ok(&effort, &["low", "medium", "high", "xhigh", "max"]);
                self.prefs.mode = ok(
                    &mode,
                    &[
                        "manual",
                        "acceptEdits",
                        "plan",
                        "auto",
                        "dontAsk",
                        "bypassPermissions",
                    ],
                );
                self.prefs.save();
                self.new_opts();
            }
            Cmd::Answer { id, choice } => {
                if let Some(p) = self.asks.remove(&id) {
                    if choice == "always" {
                        // 記住工具（指令要一模一樣）：同一段對話再問就直接放行
                        let tool = match &p {
                            Pending::Mcp(a) => allow_key(&a.tool, &a.input),
                            Pending::Acp { .. } => String::new(),
                        };
                        if !tool.is_empty() {
                            self.allowed.insert(tool);
                        }
                    }
                    self.reply(p, &choice);
                }
            }
            Cmd::Send { text, files } => self.send(text, files),
            Cmd::Icon { source, path } => {
                if let Err(e) = self
                    .prefs
                    .set_icon(&source, path.as_deref().map(std::path::Path::new))
                {
                    self.ui.call("toast", &json!(e));
                }
                self.prefs.save();
                self.sessions();
            }
            Cmd::Rename { source, name } => {
                let n: String = name.trim().chars().take(40).collect();
                self.prefs.source(&source).name = (!n.is_empty()).then_some(n);
                self.prefs.save();
                self.sessions();
            }
            Cmd::Collapse { source, collapsed } => {
                self.prefs.source(&source).collapsed = collapsed;
                self.prefs.save();
            }
            Cmd::Refresh => self.refresh(),
            Cmd::AddSource {
                kind,
                name,
                host,
                jump,
                url,
                model,
                key,
                command,
            } => {
                if let Err(e) = self.prefs.add_source(prefs::NewSource { kind, name, host, jump, url, model, key, command }) {
                    self.ui.call("toast", &json!(e));
                    return;
                }
                self.sessions();
            }
            Cmd::Settings => {
                // 請桌面寵物那隻打開設定，直接到「聊天」那一區
                let _ = std::fs::write(crate::config::dir().join("open-settings"), "settings:chat");
            }
            Cmd::PetClip { state } => {
                if let Some(path) = pet_clip(&state) {
                    self.ui.call("petClip", &json!({"state": state, "path": path}));
                }
            }
            Cmd::QuitAll => {
                let _ = std::fs::write(crate::config::dir().join("open-settings"), "quit");
            }
            Cmd::Font { size } => {
                let _ = std::fs::write(crate::config::dir().join("open-settings"), format!("chat_font:{}", size.clamp(12, 20)));
            }
            Cmd::RemoveSource { source } => {
                if self.prefs.remove_source(&source) {
                    self.lists.remove(&source);
                    if self.cur.source == source {
                        self.reset_source();
                    }
                    self.sessions();
                }
            }
            Cmd::Git { action, path, arg } => {
                let local = matches!(
                    self.source(&self.cur.source).map(|s| s.backend),
                    Some(Backend::Claude(None) | Backend::Acp(_))
                );
                let cwd = PathBuf::from(&self.cur.cwd);
                if !local || !cwd.is_dir() {
                    self.ui.call(
                        "git",
                        &json!({"action": action, "error": "Git 面板目前只支援本機的資料夾"}),
                    );
                    return;
                }
                let tx = self.tx.clone();
                thread::spawn(move || {
                    let _ = tx.send(Event::Git(git::act(&cwd, &action, &path, &arg)));
                });
            }
            Cmd::Stop => {
                self.stop();
                self.ui
                    .call("ev", &json!({"kind": "done", "stopped": true}));
            }
        }
    }
}

/// `mode`：空＝一般、"mini"＝點人物開的小視窗、"quick"＝快速提問、"window"＝另開的視窗（不搶單一視窗）
pub fn run(mode: &str) {
    let mini = mode == "mini";
    let quick = mode == "quick";
    let (tx, rx) = mpsc::channel();
    if mode != "window" && !single(&tx, mini, if quick { "quick.port" } else { "chat.port" }) {
        return;
    }
    if mini {
        let _ = tx.send(Event::Focus(true)); // 畫面準備好後縮成小視窗
    }
    let ui = match Ui::open(tx.clone(), if quick { "quick" } else { "chat" }) {
        Ok(u) => u,
        Err(e) => {
            eprintln!("聊天視窗打不開：{e}");
            return;
        }
    };
    let gate = {
        let t = tx.clone();
        approve::Gate::open(move |a| {
            let _ = t.send(Event::Ask(a));
        })
        .ok()
    };
    let mut chat = Chat {
        tx,
        ui,
        root: history::root(),
        path: claude::login_path(),
        prefs: prefs::Prefs::load(),
        gate,
        asks: BTreeMap::new(),
        ask_id: 0,
        allowed: BTreeSet::new(),
        lists: HashMap::new(),
        listing: BTreeSet::new(),
        gone: BTreeSet::new(),
        cur: Cur::new("local-claude", home()),
        round: 0,
        quick,
        leaving: false,
        quiet: false,
        told: None,
        running: BTreeSet::new(),
        open: BTreeSet::new(),
        open_seen: BTreeSet::new(),
        running_at: Instant::now(),
        marked: None,
        names: BTreeSet::new(),
        synced_at: Instant::now(),
        asked: BTreeSet::new(),
        restart: false,
    };
    // 設定視窗改了 chat.json（來源、預設模型…）就重新讀；每秒看一次
    let mut seen = std::fs::read(prefs::Prefs::file()).unwrap_or_default();
    let mut ui_seen = ui_config();
    loop {
        match rx.recv_timeout(std::time::Duration::from_secs(1)) {
            Ok(e) => {
                let go = chat.handle(e);
                chat.tell_pet();
                chat.tell_running();
                if !go {
                    break;
                }
            }
            Err(mpsc::RecvTimeoutError::Timeout) => {
                chat.tell_pet();
                chat.tell_running();
            }
            Err(mpsc::RecvTimeoutError::Disconnected) => break,
        }
        if let Some(e) = store::take_error() {
            chat.ui.call("toast", &json!(e));
        }
        // 換了玻璃效果：先讓出單一視窗的位置（拿掉埠檔、關掉畫面），再開新的回到同一段對話
        if chat.restart && !quick {
            let k = chat.key();
            let _ = std::fs::remove_file(crate::config::dir().join("chat.port"));
            drop(chat);
            open_chat_window(k.as_deref());
            return;
        }
        // 快速提問按了放大、在等回答完：回答已經結束（或出錯）就結束這個小視窗
        if chat.leaving && !chat.cur.answering {
            if let Some(k) = chat.key().filter(|_| !chat.quiet) {
                open_in_chat(&k);
            }
            break;
        }
        // 設定視窗改了外觀、送出鍵…就馬上套用
        let u = ui_config();
        if u != ui_seen {
            ui_seen = u;
            chat.ui.call("config", &ui_seen);
        }
        let now = std::fs::read(prefs::Prefs::file()).unwrap_or_default();
        if now != seen {
            seen = now;
            let mine = serde_json::to_vec_pretty(&chat.prefs).unwrap_or_default();
            if seen != mine {
                let old = (chat.prefs.model.clone(), chat.prefs.effort.clone(), chat.prefs.mode.clone());
                chat.take_prefs();
                // 設定視窗改了預設模型／思考／權限：下面的選單跟著換，正在跑的 claude 下次送出時用新的
                if old != (chat.prefs.model.clone(), chat.prefs.effort.clone(), chat.prefs.mode.clone()) {
                    chat.new_opts();
                }
                // 目前的來源被移除了：回到第一個來源
                if chat.source(&chat.cur.source).is_none() {
                    chat.reset_source();
                }
                chat.refresh();
            }
        }
    }
    chat.stop();
    chat.tell_running();
}
