//! 設定視窗的「管家」：另一個程序，由寵物打開。畫面是 Flutter 做的小程式（`app/`），
//! 這裡負責資料、檢查、匯入匯出，畫面只負責顯示和把操作傳回來。
//!
//! 寵物 ⇄ 管家 ⇄ 畫面，兩段都用標準輸入／輸出傳一行一個 JSON。任何一端關掉，整串就跟著結束。

use crate::{
    config::{self, BUILTIN_STATES, Config, is_key},
    hooks,
    i18n::Lang,
    library::{self, Backup, Outcome},
    link::{self, Status, ToPet, ToSettings},
    update, wallpaper,
};
use serde::Deserialize;
use serde_json::{Value, json};
use std::{
    borrow::Cow,
    fs,
    io::Write,
    path::{Path, PathBuf},
    process::{Child, ChildStdin, Command, Stdio},
    sync::mpsc,
    thread,
};

/// 畫面要用的圖：內建人物、匯入的人物、桌布
fn asset(path: &str) -> Option<Cow<'static, [u8]>> {
    let mut it = path.trim_start_matches('/').split('/');
    match (it.next()?, it.next()?, it.next(), it.next()) {
        ("wallpaper", i, None, None) => wallpaper::image(i.parse().ok()?).map(|(_, b)| b.into()),
        (kind @ ("thumb" | "clip"), id, Some(state), None) if is_key(id) && is_key(state) => {
            let thumb = kind == "thumb";
            let only = id
                .strip_prefix("goku-")
                .filter(|s| BUILTIN_STATES.contains(s));
            if id == config::GOKU || only.is_some() {
                return Some(small(only.unwrap_or(state), thumb).into());
            }
            if thumb {
                return library::thumb(id, state).map(Cow::Owned);
            }
            library::source(id, state).read().map(Cow::Owned)
        }
        _ => None,
    }
}

/// 內建人物在設定視窗裡用小圖，桌面上才用無損原檔
fn small(state: &str, thumb: bool) -> &'static [u8] {
    macro_rules! pair {
        ($s:literal) => {
            if thumb {
                &include_bytes!(concat!("../packs/goku/ui/", $s, "-thumb.webp"))[..]
            } else {
                &include_bytes!(concat!("../packs/goku/ui/", $s, ".webp"))[..]
            }
        };
    }
    match state {
        "working" => pair!("working"),
        "happy" => pair!("happy"),
        "sleeping" => pair!("sleeping"),
        "waiting" => pair!("waiting"),
        _ => pair!("idle"),
    }
}

/// 畫面送來的指令。檔案的路徑由畫面用系統的選檔視窗選好再送來。
#[derive(Deserialize, Debug)]
#[serde(tag = "cmd", rename_all = "snake_case")]
enum Cmd {
    /// 畫面準備好了，要全部資料
    Ready,
    /// 要一張圖；回覆時帶同一個 id
    Asset {
        id: u32,
        path: String,
    },
    Save {
        config: Box<Config>,
    },
    /// 打開或關掉匯入、顯示時機、台詞、備份；同時只會有一個
    Open {
        kind: Kind,
        arg: String,
    },
    Close,
    Place {
        screen: usize,
        x: f64,
        y: f64,
    },
    Autostart {
        on: bool,
    },
    /// 匯入：角色動畫、整套、備份檔（看目前開著哪一個）
    Import {
        path: PathBuf,
    },
    ExportPack {
        path: PathBuf,
    },
    SamplePack {
        path: PathBuf,
    },
    SampleClip {
        path: PathBuf,
    },
    ExportAll {
        parts: Vec<String>,
        path: PathBuf,
    },
    ImportAll {
        parts: Vec<String>,
    },
    RemoveCharacter {
        id: String,
    },
    Reset,
    Undo,
    Link {
        to: String,
    },
    CheckUpdate,
    /// 解除安裝（macOS）；prompt = 要密碼時顯示的說明
    #[cfg(target_os = "macos")]
    Uninstall {
        wipe: bool,
        prompt: String,
    },
    /// 聊天的設定（存在 chat.json）：讀、加來源、移除、改名、換圖示、預設模型
    ChatGet,
    /// 快速提問的設定：最近的對話和每個來源用過的資料夾
    QuickList,
    ChatAdd {
        source: crate::chat::prefs::NewSource,
    },
    ChatRemove {
        id: String,
    },
    /// 啟用從備份匯入的指令來源
    ChatEnable {
        id: String,
    },
    ChatRename {
        id: String,
        name: String,
    },
    ChatIcon {
        id: String,
        path: Option<PathBuf>,
    },
    ChatDefaults {
        model: Option<String>,
        effort: Option<String>,
        mode: Option<String>,
    },
    /// 匯出聊天設定（keys = 連 API 金鑰一起）
    ChatExport {
        path: PathBuf,
        #[serde(default)]
        keys: bool,
    },
    ChatImport {
        path: PathBuf,
    },
    /// AI 工具的帳號狀態；keys 空的 = 全部（`local:claude`、`<SSH 來源>:claude`）
    AuthStatus {
        #[serde(default)]
        keys: Vec<String>,
    },
    /// 登入、登出、安裝（login / logout / install）
    AuthAction {
        key: String,
        action: String,
    },
    /// 選單「結束 Kumohane AI（包含桌面寵物）」
    QuitAll,
    /// 聊天視窗的背景圖：複製一份到設定資料夾；None＝拿掉
    ChatBg {
        path: Option<PathBuf>,
    },
    /// 換了玻璃效果：聊天視窗和設定視窗都重開才會套用（畫面已經先問過使用者）
    Relaunch,
}

#[derive(Clone, Copy, PartialEq, Deserialize, Debug)]
#[serde(rename_all = "lowercase")]
enum Kind {
    Lines,
    Import,
    When,
    /// 全部設定的匯出與匯入
    Transfer,
}

enum Event {
    /// 寵物送來的；None = 寵物關了
    Pet(Option<ToSettings>),
    /// 畫面送來的；None = 畫面關了
    Ui(Option<Cmd>),
    /// 匯入檢查完了；Some = 設定也變了
    Imported(Outcome, Option<Box<Config>>),
    Opened(Box<Result<Backup, String>>),
    Checked(Result<Option<String>, String>),
    /// App 移走了沒（false = 按了取消），以及資料要不要一起刪
    #[cfg(target_os = "macos")]
    Uninstalled(Result<bool, String>, bool),
    /// 某個 AI 工具的帳號狀態查好了
    Auth(String, Value),
}

/// 畫面程式放在哪裡。開發時用 `app/build` 裡剛做好的。
pub(crate) fn ui_exe() -> Option<PathBuf> {
    let me = std::env::current_exe().ok()?;
    let dir = me.parent()?;
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    #[cfg(target_os = "macos")]
    let list = [
        dir.join("../Resources/KumohaneSettings.app/Contents/MacOS/KumohaneSettings"),
        root.join(
            "app/build/macos/Build/Products/Release/KumohaneSettings.app/Contents/MacOS/KumohaneSettings",
        ),
        root.join(
            "app/build/macos/Build/Products/Debug/KumohaneSettings.app/Contents/MacOS/KumohaneSettings",
        ),
    ];
    #[cfg(windows)]
    let list = [
        dir.join("settings/kumohane_settings.exe"),
        root.join("app/build/windows/x64/runner/Release/kumohane_settings.exe"),
        root.join("app/build/windows/x64/runner/Debug/kumohane_settings.exe"),
    ];
    list.into_iter().find(|p| p.is_file())
}

struct Ui {
    child: Child,
    input: ChildStdin,
}

impl Ui {
    /// `c`：用這份設定的玻璃效果與語言開（連著寵物時檔案可能還沒存好，所以不從檔案讀）
    fn open(tx: mpsc::Sender<Event>, c: &Config) -> std::io::Result<Self> {
        let exe = ui_exe().ok_or_else(|| std::io::Error::other("找不到設定畫面的程式"))?;
        let mut child = Command::new(exe)
            .envs(c.glass_env())
            .args(c.ui_args())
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

    /// 呼叫畫面裡的函式
    fn call(&mut self, f: &str, arg: &Value) {
        let mut b = serde_json::to_vec(&json!({"call": f, "arg": arg})).unwrap_or_default();
        b.push(b'\n');
        let _ = self.input.write_all(&b).and_then(|()| self.input.flush()); // 失敗代表畫面正在關
    }
}

impl Drop for Ui {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait(); // 不留殭屍程序
    }
}

/// 給畫面讀的圖片暫存；設定視窗關掉時整個刪掉
fn ui_cache() -> PathBuf {
    std::env::temp_dir().join(format!("kintoun-ui-{}", std::process::id()))
}

fn undo_file() -> PathBuf {
    config::dir().join("before-import.json")
}

struct Settings {
    tx: mpsc::Sender<Event>,
    /// 由寵物打開（改動送給寵物存）；否則直接讀寫設定檔
    linked: bool,
    start: String,
    /// 要打開哪一區：chat、pet，空的＝首頁
    area: String,
    config: Config,
    status: Status,
    ui: Option<Ui>,
    /// 正開著的小視窗與它的參數
    child: Option<(Kind, String)>,
    backup: Option<Backup>,
    /// 正在重開畫面：舊畫面關掉時送來的「畫面關了」不是要結束
    relaunching: bool,
}

impl Settings {
    fn lang(&self) -> Lang {
        Lang::pick(&self.config.lang)
    }

    fn call(&mut self, f: &str, arg: &Value) {
        if let Some(u) = &mut self.ui {
            u.call(f, arg);
        }
    }

    fn to_pet(&self, m: &ToPet) {
        if self.linked {
            let _ = link::send(&mut std::io::stdout().lock(), m);
        }
    }

    /// 畫面需要的全部資料
    fn data(&self) -> Value {
        json!({
            "config": self.config,
            "characters": library::list(),
            "lang": self.lang().code(),
            "canUndo": undo_file().exists(),
        })
    }

    /// 打開畫面；打不開就說明原因並結束
    fn show(&mut self) -> bool {
        match Ui::open(self.tx.clone(), &self.config) {
            Ok(u) => {
                self.ui = Some(u);
                true
            }
            Err(e) => {
                rfd::MessageDialog::new()
                    .set_level(rfd::MessageLevel::Error)
                    .set_title("Kumohane AI")
                    .set_description(format!(
                        "設定視窗打不開，請重新安裝。\nCould not open the settings window. Please reinstall.\n\n{e}"
                    ))
                    .show();
                false
            }
        }
    }

    /// 設定變了：存起來，並通知畫面
    fn store(&mut self, mut c: Config, echo: bool) {
        let sent = c.clone();
        c.sanitize();
        // 內容被修正過，或語言變了，畫面也要更新
        let fixed = c != sent || c.lang != self.config.lang;
        self.config = c;
        if self.linked {
            self.to_pet(&ToPet::Config(Box::new(self.config.clone())));
        } else {
            let _ = self.config.save();
        }
        if echo || fixed {
            let d = self.data();
            self.call("onData", &d);
        }
    }

    /// 在背景檢查並匯入檔案，結果用事件送回來
    fn import(&mut self, path: PathBuf) {
        let Some((kind, arg)) = self.child.clone() else {
            return;
        };
        let (tx, lang, mut c) = (self.tx.clone(), self.lang(), self.config.clone());
        self.call("onBusy", &json!(true));
        thread::spawn(move || {
            let e = match kind {
                Kind::Transfer => Event::Opened(Box::new(Backup::open(&path))),
                _ => {
                    let o = if arg == "pack" {
                        library::import_pack(&mut c, &path, &|k| {
                            lang.state(k).map_or_else(|| k.to_owned(), str::to_owned)
                        })
                    } else {
                        library::import_one(&mut c, &arg, &path)
                    };
                    let c = o.ok.then(|| Box::new(c));
                    Event::Imported(o, c)
                }
            };
            let _ = tx.send(e);
        });
    }

    /// 匯出檔案並回報結果
    fn export(&mut self, path: &Path, write: impl FnOnce(&Path) -> std::io::Result<()>) {
        let o = match write(path) {
            Ok(()) => Outcome {
                ok: true,
                lines: vec![(
                    true,
                    format!(
                        "已存到 {}",
                        path.file_name().unwrap_or_default().to_string_lossy()
                    ),
                )],
            },
            Err(e) => Outcome::fail(format!("存不進去：{e}")),
        };
        self.call("onResult", &json!(o));
    }

    /// 把聊天設定整份送回畫面（有錯誤時順便帶上）
    fn chat_reply(&mut self, error: Option<String>) {
        let mut v = crate::chat::describe();
        v["error"] = json!(error.or_else(crate::chat::store::take_error));
        self.call("chatPrefs", &v);
    }

    /// 匯入匯出的結果：成功的訊息或錯誤，跟著聊天設定一起送回去
    fn chat_notice(&mut self, r: Result<String, String>) {
        let mut v = crate::chat::describe();
        match r {
            Ok(m) => v["notice"] = json!(m),
            Err(e) => v["error"] = json!(e),
        }
        self.call("chatPrefs", &v);
    }

    fn init(&self) -> Value {
        let mut init = self.data();
        init["status"] = json!(self.status);
        init["screens"] = json!(wallpaper::screens());
        init["version"] = json!(env!("CARGO_PKG_VERSION"));
        init["relayPort"] = json!(crate::relay::PORT);
        init["exe"] = json!(
            std::env::current_exe()
                .unwrap_or_default()
                .to_string_lossy()
        );
        init["start"] = json!(self.start);
        let (pet, chat) = crate::config::components();
        init["comps"] = json!({"pet": pet, "chat": chat});
        init["area"] = json!(self.area);
        init
    }

    /// false = 該結束了
    fn command(&mut self, cmd: Cmd) -> bool {
        match cmd {
            Cmd::Relaunch => {
                crate::chat::restart_window();
                self.relaunching = true;
                self.ui = None;
                self.start.clear();
                if !self.show() {
                    return false;
                }
            }
            Cmd::Ready => {
                let i = self.init();
                self.call("init", &i);
            }
            Cmd::Asset { id, path } => {
                // 圖片寫成暫存檔讓畫面自己讀：幾 MB 的圖如果塞進文字訊息，畫面那邊要多用好幾倍記憶體
                let file = asset(&path).and_then(|b| {
                    let f = ui_cache().join(format!("{id}"));
                    fs::create_dir_all(ui_cache()).ok()?;
                    fs::write(&f, b).ok()?;
                    Some(f)
                });
                self.call("asset", &json!({"id": id, "file": file}));
            }
            Cmd::Save { config } => self.store(*config, false),
            Cmd::Open { kind, arg } => {
                if arg.len() < 100 {
                    self.child = Some((kind, arg));
                }
            }
            Cmd::Close => {
                self.child = None;
                self.backup = None;
            }
            Cmd::Place { screen, x, y } => self.to_pet(&ToPet::Place { screen, x, y }),
            Cmd::Autostart { on } => self.to_pet(&ToPet::Autostart(on)),
            Cmd::Import { path } => self.import(path),
            Cmd::ExportPack { path } => {
                let p = self.config.active().clone();
                self.export(&path, |f| library::export_pack(&p, f));
            }
            Cmd::SamplePack { path } => self.export(&path, |f| {
                library::export_pack(&config::Profile::default(), f)
            }),
            Cmd::SampleClip { path } => {
                self.export(&path, |f| fs::write(f, library::builtin_clip("idle")));
            }
            Cmd::ExportAll { parts, path } => {
                let c = self.config.clone();
                self.export(&path, |f| library::export_all(&c, &parts, f));
            }
            Cmd::ImportAll { parts } => {
                let Some(b) = self.backup.take() else {
                    return true;
                };
                let before = serde_json::to_vec(&self.config).unwrap_or_default();
                let o = match fs::write(undo_file(), before)
                    .map_err(|e| format!("存不進去：{e}"))
                    .and_then(|()| b.apply(&self.config, &parts))
                {
                    Ok(c) => {
                        self.store(c, true);
                        Outcome {
                            ok: true,
                            lines: vec![(true, "匯入完成".into())],
                        }
                    }
                    Err(e) => Outcome::fail(e),
                };
                self.call("onResult", &json!(o));
            }
            Cmd::RemoveCharacter { id } => {
                let mut c = self.config.clone();
                library::remove(&mut c, &id);
                self.store(c, true);
            }
            Cmd::Reset => self.store(
                Config {
                    lang: self.config.lang.clone(),
                    ..Config::default()
                },
                true,
            ),
            Cmd::Undo => {
                let old = fs::read(undo_file())
                    .ok()
                    .and_then(|b| serde_json::from_slice(&b).ok());
                let _ = fs::remove_file(undo_file());
                match old {
                    Some(c) => self.store(c, true),
                    None => {
                        let d = self.data();
                        self.call("onData", &d);
                    }
                }
            }
            Cmd::Link { to } => {
                let path = match to.as_str() {
                    "issues" => "/issues",
                    "release" => "/releases/latest",
                    "licenses" => "/blob/main/docs/THIRD_PARTY.md",
                    _ => "",
                };
                let _ = open::that_detached(format!("{}{path}", update::REPO));
            }
            Cmd::ChatGet => self.chat_reply(None),
            Cmd::QuickList => {
                let v = crate::chat::quick_list();
                self.call("quickList", &v);
            }
            Cmd::ChatAdd { source } => {
                let mut p = crate::chat::prefs::Prefs::load();
                let e = p.add_source(source).err();
                self.chat_reply(e);
            }
            Cmd::ChatRemove { id } => {
                let mut p = crate::chat::prefs::Prefs::load();
                p.remove_source(&id);
                self.chat_reply(None);
            }
            Cmd::ChatEnable { id } => {
                crate::chat::prefs::Prefs::load().enable(&id);
                self.chat_reply(None);
            }
            Cmd::ChatRename { id, name } => {
                let mut p = crate::chat::prefs::Prefs::load();
                let n: String = name.trim().chars().take(40).collect();
                p.source(&id).name = (!n.is_empty()).then_some(n);
                p.save();
                self.chat_reply(None);
            }
            Cmd::ChatIcon { id, path } => {
                let mut p = crate::chat::prefs::Prefs::load();
                let e = p.set_icon(&id, path.as_deref()).err();
                p.save();
                self.chat_reply(e);
            }
            Cmd::ChatDefaults { model, effort, mode } => {
                let mut p = crate::chat::prefs::Prefs::load();
                let ok = |v: Option<String>, list: &[&str]| v.filter(|x| list.contains(&x.as_str()));
                p.model = model.filter(|m| !m.is_empty() && m.len() < 80);
                p.effort = ok(effort, &["low", "medium", "high", "xhigh", "max"]);
                p.mode = ok(mode, &["manual", "acceptEdits", "plan", "auto", "dontAsk", "bypassPermissions"]);
                p.save();
                self.chat_reply(None);
            }
            Cmd::ChatBg { path } => {
                let mut c = self.config.clone();
                match path.map(|p| set_chat_bg(&p)) {
                    Some(Err(e)) => {
                        self.chat_notice(Err(e));
                        return true;
                    }
                    Some(Ok(dest)) => c.chat_bg = dest,
                    None => c.chat_bg.clear(),
                }
                let old = self.config.chat_bg.clone();
                if !old.is_empty() && old != c.chat_bg {
                    let _ = fs::remove_file(&old);
                }
                self.store(c, true);
            }
            Cmd::QuitAll => {
                let _ = fs::write(config::dir().join("open-settings"), "quit");
            }
            Cmd::ChatExport { path, keys } => {
                let r = crate::chat::backup::export(&path, &self.config, keys);
                self.chat_notice(r);
            }
            Cmd::ChatImport { path } => {
                let mut c = self.config.clone();
                let r = crate::chat::backup::import(&path, &mut c);
                if r.is_ok() {
                    self.store(c, true);
                }
                self.chat_notice(r);
            }
            Cmd::AuthStatus { keys } => {
                let keys = if keys.is_empty() { auth_keys() } else { keys };
                for k in keys {
                    let tx = self.tx.clone();
                    thread::spawn(move || {
                        let v = match auth_target(&k) {
                            Some((tool, ssh)) => {
                                let path = if ssh.is_none() { crate::chat::claude_login_path() } else { None };
                                crate::chat::auth::status(&tool, ssh.as_ref(), path.as_deref())
                            }
                            None => json!({"error": "找不到這個來源"}),
                        };
                        let _ = tx.send(Event::Auth(k, v));
                    });
                }
            }
            Cmd::AuthAction { key, action } => {
                let tx = self.tx.clone();
                thread::spawn(move || {
                    let r = auth_action(&key, &action);
                    let mut v = json!({"pending": true});
                    if let Ok(Some(done)) = &r {
                        let _ = tx.send(Event::Auth(key.clone(), v.clone()));
                        // 等終端機裡的指令跑完：成功就重新查一次，失敗就告訴使用者
                        v = match crate::chat::auth::wait_done(done, std::time::Duration::from_secs(900)) {
                            Some(0) | None => match auth_target(&key) {
                                Some((tool, ssh)) => {
                                    let path = if ssh.is_none() { crate::chat::claude_login_path() } else { None };
                                    crate::chat::auth::status(&tool, ssh.as_ref(), path.as_deref())
                                }
                                None => v,
                            },
                            Some(code) => json!({"failed": format!("終端機裡的指令沒有成功（代碼 {code}），請看終端機視窗的訊息")}),
                        };
                    } else if let Err(e) = r {
                        v = json!({"failed": e});
                    } else if action == "logout"
                        && let Some((tool, ssh)) = auth_target(&key)
                    {
                        let path = if ssh.is_none() { crate::chat::claude_login_path() } else { None };
                        v = crate::chat::auth::status(&tool, ssh.as_ref(), path.as_deref());
                    }
                    let _ = tx.send(Event::Auth(key, v));
                });
            }
            Cmd::CheckUpdate => {
                let tx = self.tx.clone();
                thread::spawn(move || {
                    let _ = tx.send(Event::Checked(update::check()));
                });
            }
            #[cfg(target_os = "macos")]
            Cmd::Uninstall { wipe, prompt } => {
                let tx = self.tx.clone();
                thread::spawn(move || {
                    let _ = tx.send(Event::Uninstalled(crate::uninstall::remove_app(&prompt), wipe));
                });
            }
        }
        true
    }

    /// false = 該結束了
    fn handle(&mut self, e: Event) -> bool {
        match e {
            Event::Ui(None) if self.relaunching => self.relaunching = false,
            Event::Pet(None) | Event::Ui(None) => return false,
            Event::Pet(Some(ToSettings::Config(c))) => {
                self.config = *c;
                if self.ui.is_none() {
                    return self.show(); // 第一次收到設定才打開畫面
                }
                let d = self.data();
                self.call("onData", &d);
            }
            Event::Pet(Some(ToSettings::Status(s))) => {
                self.status = *s;
                let s = json!(self.status);
                self.call("onStatus", &s);
            }
            Event::Pet(Some(ToSettings::Focus)) => self.call("focus", &Value::Null),
            Event::Pet(Some(ToSettings::Area(a))) => {
                self.area = a.clone(); // 畫面還沒好的話，init 時帶過去
                self.call("area", &json!(a));
            }
            Event::Ui(Some(cmd)) => return self.command(cmd),
            Event::Imported(o, c) => {
                if let Some(c) = c {
                    // 檢查的時候設定可能又改了，只帶入人物與設定檔
                    let mut now = self.config.clone();
                    (now.profiles, now.profile) = (c.profiles, c.profile);
                    self.store(now, true);
                }
                self.call("onBusy", &json!(false));
                self.call("onResult", &json!(o));
            }
            Event::Opened(r) => {
                self.call("onBusy", &json!(false));
                match *r {
                    Ok(b) => {
                        let o = json!({"ok": true, "lines": b.lines(), "parts": b.parts()});
                        self.call("onResult", &o);
                        self.backup = Some(b);
                    }
                    Err(e) => {
                        let lines = [(false, e), (false, "沒有改動任何設定".to_owned())];
                        self.call(
                            "onResult",
                            &json!({"ok": false, "lines": lines, "parts": []}),
                        );
                        self.backup = None;
                    }
                }
            }
            Event::Auth(key, v) => self.call("authStatus", &json!({"key": key, "status": v})),
            Event::Checked(r) => {
                let v = match r {
                    Ok(v) => json!({"latest": v}),
                    Err(_) => json!({"error": true}),
                };
                self.call("onUpdate", &v);
            }
            #[cfg(target_os = "macos")]
            Event::Uninstalled(r, wipe) => match r {
                // 剩下的交給主程式（它結束時會連這個視窗一起關）
                Ok(true) => {
                    let _ = fs::write(config::dir().join("open-settings"), if wipe { "uninstall:wipe" } else { "uninstall" });
                }
                Ok(false) => self.call("onUninstall", &json!("")),
                Err(e) => self.call("onUninstall", &json!(e)),
            },
        }
        true
    }
}

/// 背景圖複製到設定資料夾的 chat-bg/（原檔搬走也不影響）
fn set_chat_bg(p: &Path) -> Result<String, String> {
    let ext = p
        .extension()
        .and_then(|e| e.to_str())
        .map(str::to_lowercase)
        .filter(|e| ["png", "jpg", "jpeg", "gif", "webp"].contains(&e.as_str()))
        .ok_or("只能用 PNG、JPG、GIF、WebP 圖片")?;
    if fs::metadata(p).map_err(|e| e.to_string())?.len() > 30 << 20 {
        return Err("圖片太大（最多 30 MB）".into());
    }
    let dir = config::dir().join("chat-bg");
    fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let stamp = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_millis());
    let dest = dir.join(format!("bg-{stamp}.{ext}"));
    fs::copy(p, &dest).map_err(|e| format!("存不進去：{e}"))?;
    Ok(dest.to_string_lossy().into_owned())
}

/// `start` 開發用：空字串開設定，`lines:狀態`、`import:狀態`、`when:狀態`、`transfer:export` 直接開小視窗
pub fn run(linked: bool, start: &str) {
    let (tx, rx) = mpsc::channel();
    if linked {
        let t = tx.clone();
        link::listen(std::io::stdin(), move |m| {
            let _ = t.send(Event::Pet(m));
        });
    }
    let mut app = Settings {
        tx,
        linked,
        start: start.to_owned(),
        area: String::new(),
        config: if linked {
            Config::default()
        } else {
            Config::load().0
        },
        // 人物沒在跑時，預覽先放在預設的右下角
        status: Status { x: 1.0, y: 1.0, ..Status::default() },
        ui: None,
        child: None,
        backup: None,
        relaunching: false,
    };
    if !linked {
        app.status.found = hooks::Tool::ALL
            .iter()
            .map(|t| (t.key().into(), t.found()))
            .collect();
        app.status.apps = crate::platform::running_apps();
        if !app.show() {
            return;
        }
    }
    // 螢幕和桌布要在主執行緒讀（macOS 的規定），所以事件都在這裡處理
    for e in rx {
        if !app.handle(e) {
            break;
        }
    }
    drop(app.ui.take());
    let _ = fs::remove_dir_all(ui_cache());
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn serves_only_its_own_files() {
        assert!(asset("/thumb/goku/working").is_some());
        assert_eq!(
            asset("/thumb/goku-happy/idle").unwrap(),
            small("happy", true)
        );
        for p in [
            "/../Cargo.toml",
            "/clip/..%2f/x",
            "/clip/../x",
            "/clip/a/b/c",
            "/thumb/own-1/../x",
            "/etc/passwd",
        ] {
            assert!(asset(p).is_none(), "{p}");
        }
    }

    #[test]
    fn understands_page_commands() {
        let c: Cmd = serde_json::from_str(r#"{"cmd":"open","kind":"when","arg":"idle"}"#).unwrap();
        assert!(matches!(
            c,
            Cmd::Open {
                kind: Kind::When,
                ..
            }
        ));
        assert!(serde_json::from_str::<Cmd>(r#"{"cmd":"run","arg":"rm"}"#).is_err());
    }
}

/// 全部要查的帳號：這台電腦的每個工具，加上每個 SSH 來源的 Claude Code
fn auth_keys() -> Vec<String> {
    let mut v: Vec<String> = crate::chat::auth::TOOLS.iter().map(|t| format!("local:{t}")).collect();
    for a in crate::chat::prefs::Prefs::load().added {
        if a.kind == "ssh" {
            v.push(format!("{}:claude", a.id));
        }
    }
    v
}

/// `local:agy` → (agy, 本機)；`ssh-xxx:claude` → (claude, 那台主機)
fn auth_target(key: &str) -> Option<(String, Option<crate::chat::remote::Ssh>)> {
    let (who, tool) = key.split_once(':')?;
    if !crate::chat::auth::TOOLS.contains(&tool) {
        return None;
    }
    if who == "local" {
        return Some((tool.to_owned(), None));
    }
    let a = crate::chat::prefs::Prefs::load().added.into_iter().find(|a| a.id == who && a.kind == "ssh")?;
    Some((
        tool.to_owned(),
        Some(crate::chat::remote::Ssh {
            host: a.host,
            jump: (!a.jump.is_empty()).then_some(a.jump),
        }),
    ))
}

/// Ok(Some(檔案)) = 開了終端機，指令跑完會寫進那個檔案
fn auth_action(key: &str, action: &str) -> Result<Option<PathBuf>, String> {
    use crate::chat::auth;
    let (tool, ssh) = auth_target(key).ok_or("找不到這個來源")?;
    if action == "install"
        && ssh.is_none()
        && let Some(url) = auth::site(&tool)
    {
        let _ = open::that_detached(url);
        return Ok(None);
    }
    let cmd = auth::command(&tool, action, ssh.is_some()).ok_or("這個工具不支援")?;
    let path = if ssh.is_none() { crate::chat::claude_login_path() } else { None };
    // npm 裝的工具：這台沒有 Node.js 就先帶去下載頁
    if ssh.is_none() && cmd.starts_with("npm ") && crate::chat::which("npm", path.as_deref()).is_none() {
        let _ = open::that_detached("https://nodejs.org/");
        return Err("要先安裝 Node.js（已經打開下載頁），裝好再按一次".into());
    }
    if action == "logout" {
        return auth::run_quiet(&cmd, ssh.as_ref(), path.as_deref()).map(|()| None);
    }
    let what = match action {
        "login" => "登入",
        "install" => "安裝",
        "update" => "更新",
        _ => action,
    };
    let (title, line) = match &ssh {
        Some(s) => (format!("Kumohane AI：在 {} {what} {}", s.host, auth::name(&tool)), s.terminal_line(&cmd)),
        None => (format!("Kumohane AI：{what} {}", auth::name(&tool)), cmd),
    };
    auth::open_terminal(&title, &line, path.as_deref()).map(Some)
}
