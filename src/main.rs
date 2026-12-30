#![cfg_attr(windows, windows_subsystem = "windows")] // 不要跳出黑色主控台

mod anim;
mod canvas;
mod chat;
mod clip;
mod config;
mod engine;
mod hooks;
mod i18n;
mod layout;
mod library;
mod lines;
mod link;
mod menu;
mod platform;
mod relay;
mod sessions;
mod settings_window;
mod text;
#[cfg(target_os = "macos")]
mod uninstall;
mod update;
mod wallpaper;

use canvas::Canvas;
use clip::Clip;
use config::{Config, Level, Line, Trigger};
use engine::Facts;
use i18n::Lang;
use layout::{BUBBLE_H, Pet, Rect, Screen, screen_of};
use link::{Status, ToPet, ToSettings};
use menu::{Action, AppMenu, View};
use std::{
    fs, thread,
    time::{Duration, Instant, SystemTime, UNIX_EPOCH},
};
use text::Picture;
use tray_icon::{MouseButton as TrayButton, MouseButtonState, TrayIcon, TrayIconBuilder, TrayIconEvent, menu::MenuEvent};
use winit::{
    application::ApplicationHandler,
    dpi::PhysicalSize,
    event::{ElementState, MouseButton, StartCause, WindowEvent},
    event_loop::{ActiveEventLoop, ControlFlow, EventLoopProxy},
    window::{Window, WindowId},
};

const CHECK_EVERY: Duration = Duration::from_secs(1);
const BUBBLE_FOR: f32 = 3.4;
const BUBBLE_FADE: f32 = 0.4;
/// 對話泡泡裡的文字最寬多少（設計尺寸）
const TEXT_W: f32 = 296.0;
const UPDATE_EVERY: Duration = Duration::from_secs(24 * 3600);

enum Event {
    Menu(MenuEvent),
    /// 按了選單列（Windows 是通知區域）的圖示
    Tray(TrayIconEvent),
    /// 背景畫好的台詞
    Picture(u32, Picture),
    /// None = 設定視窗關了
    Settings(Option<ToPet>),
    Update(String),
    /// 全域快捷鍵
    Hotkey,
}

struct Bubble {
    picture: Picture,
    since: Instant,
}

struct Drag {
    cursor: (f64, f64),
    pet: (f64, f64),
    moved: bool,
}

/// 已經在執行時又被打開一次，就用這個檔案請原本那隻打開設定
fn open_request() -> std::path::PathBuf {
    config::dir().join("open-settings")
}

/// 隨便挑一個（不需要好的亂數，用時鐘就夠）
fn random(n: usize) -> usize {
    let t = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.subsec_nanos() as usize);
    (t / 1000) % n.max(1)
}

/// 把一格畫面組合到畫布上（畫面截圖與實際顯示共用）
fn compose(
    c: &mut Canvas,
    clip: &Clip,
    (sleeping, opacity): (bool, f32),
    pet: &Pet,
    s: &Screen,
    bubble: Option<(&Picture, f32, f32)>,
    t: f32,
) -> Rect {
    let k = (s.ui * s.px) as f32;
    let n = clip.size as f32;
    // 泡泡貼近頭頂；留一半的空隙，跳起來才不會撞到
    let drop = clip.body_top as f32 * n * 0.5;
    let room = bubble.map_or(BUBBLE_H, |(p, _, _)| {
        ((Canvas::bubble_height(p, k) - drop) / k) as f64
    });
    let win = pet.window(s, room);
    c.reset(
        (win.w * s.px).round() as usize,
        (win.h * s.px).round() as usize,
    );
    let x = ((pet.rect.x - win.x) * s.px).round() as i32;
    let y = c.h as i32 - clip.size as i32;
    c.sprite(
        &clip.pixels,
        clip.size,
        x,
        y,
        opacity * if sleeping { 0.85 } else { 1.0 },
    );
    if sleeping {
        c.zzz(
            x as f32 + n * 0.62,
            y as f32 + n * 0.34,
            k * (pet.height as f32 / 280.0).max(0.6),
            t,
        );
    }
    if let Some((p, alpha, age)) = bubble {
        let seen = (
            ((s.work.x - win.x).max(0.0) * s.px) as f32,
            ((s.work.right() - win.x).min(win.w) * s.px) as f32,
        );
        c.bubble(
            p,
            x as f32 + n / 2.0,
            seen,
            y as f32 + drop - 4.0 * k,
            k,
            alpha,
            age,
        );
    }
    win
}

fn clip_size(pet: &Pet, s: &Screen) -> usize {
    (pet.rect.h * s.px).round().max(1.0) as usize
}

struct App {
    config: Config,
    /// 有改動還沒存檔；每秒最多寫一次
    dirty: bool,
    lang: Lang,
    proxy: EventLoopProxy<Event>,
    started: Instant,
    awake_until: Option<Instant>,
    /// 目前狀態與上次看到的 AI 動靜
    state: String,
    was_busy: bool,
    forced: Option<String>,
    canvas: Canvas,
    bubble: Option<Bubble>,
    /// 台詞編號，舊的畫好時已經過期就不用
    said: u32,
    drag: Option<Drag>,
    next_frame: Instant,
    next_check: Instant,
    relay: relay::Relay,
    hook_errors: Vec<(hooks::Tool, String)>,
    window: Option<link::Window>,
    sent: Option<Status>,
    update: Option<String>,
    update_at: Option<Instant>,
    ui: Option<Ui>,
    hotkeys: Option<global_hotkey::GlobalHotKeyManager>,
    /// 目前註冊的快捷鍵（換鍵時要先取消舊的）
    hotkey_now: Option<global_hotkey::hotkey::HotKey>,
    /// 聊天視窗的選單「結束 Kumohane AI」要求整個結束
    quit_now: bool,
    /// 解除安裝：結束後要收拾的；true = 聊天和設定也刪
    #[cfg(target_os = "macos")]
    uninstall: Option<bool>,
    /// 這次是開機自動啟動的（不是自己點開）
    login: bool,
    /// 安裝了哪些元件：(桌面寵物, AI 聊天)
    comps: (bool, bool),
}

/// 事件迴圈開始後才能建立的東西
struct Ui {
    surface: platform::Surface,
    screen: Screen,
    pet: Pet,
    clip: Clip,
    menu: AppMenu,
    tray: TrayIcon,
    _window: Window,
}

fn load_clip(c: &Config, state: &str, size: usize) -> Clip {
    let who = c
        .active()
        .state(state)
        .map_or(config::GOKU, |s| s.character.as_str());
    let key = format!("{who}/{state}");
    Clip::load(&key, library::source(who, state), size)
        .or_else(|| Clip::load(&key, library::source(config::GOKU, state), size))
        .expect("內建動畫一定解得開")
}

impl App {
    fn new(proxy: EventLoopProxy<Event>) -> Self {
        let now = Instant::now();
        let (mut config, old) = Config::load();
        if old && hooks::had_claude() {
            config.tools.claude = true; // 從 1.0 升級：沿用原本的連動
        }
        App {
            lang: Lang::pick(&config.lang),
            config,
            dirty: old || !config::dir().join("settings.json").exists(),
            proxy,
            started: now,
            awake_until: None,
            state: "happy".into(),
            was_busy: false,
            forced: None,
            canvas: Canvas::new(),
            bubble: None,
            said: 0,
            drag: None,
            next_frame: now,
            next_check: now,
            relay: relay::Relay::default(),
            hook_errors: vec![],
            window: None,
            sent: None,
            update: None,
            update_at: None,
            ui: None,
            hotkeys: None,
            hotkey_now: None,
            quit_now: false,
            #[cfg(target_os = "macos")]
            uninstall: None,
            login: std::env::args().any(|a| a == "--login"),
            comps: config::components(),
        }
    }

    fn start(&mut self, el: &ActiveEventLoop) {
        let attr = platform::window_attributes(
            Window::default_attributes()
                .with_title("Kumohane AI")
                .with_decorations(false)
                .with_transparent(cfg!(target_os = "macos")) // Windows 用分層視窗，不靠 winit
                .with_resizable(false)
                .with_active(false)
                .with_visible(false)
                .with_inner_size(PhysicalSize::new(1, 1)),
        );
        let window = el.create_window(attr).expect("無法建立視窗");
        // 先顯示再改樣式：Windows 上 winit 的 set_visible 會重寫樣式
        window.set_visible(true);
        let surface = platform::Surface::new(&window);

        let proxy = self.proxy.clone();
        MenuEvent::set_event_handler(Some(move |e| {
            let _ = proxy.send_event(Event::Menu(e)); // 失敗代表程式正在結束
        }));
        let proxy = self.proxy.clone();
        TrayIconEvent::set_event_handler(Some(move |e| {
            let _ = proxy.send_event(Event::Tray(e));
        }));
        let menu = AppMenu::new(&self.config, self.lang, None, self.comps);
        // macOS：黑色範本圖，系統會依選單列深淺自動變色。Windows：深色工作列用白的、淺色用黑的
        let png: &[u8] = if cfg!(windows) && !platform::taskbar_is_light() {
            include_bytes!("../assets/tray-white.png")
        } else {
            include_bytes!("../assets/tray.png")
        };
        let (rgba, w, h) = clip::decode_still(png);
        let tray = TrayIconBuilder::new()
            .with_icon(tray_icon::Icon::from_rgba(rgba, w, h).expect("內建圖示錯誤"))
            .with_icon_as_template(cfg!(target_os = "macos"))
            .with_tooltip(self.lang.t("Kumohane AI"))
            .with_menu(Box::new(menu.menu.clone()))
            // 有裝聊天：左鍵叫出快速提問（沒裝桌面寵物也能用），右鍵才是選單
            .with_menu_on_left_click(!self.comps.1)
            .build()
            .expect("無法建立選單列圖示");

        let screens = surface.screens();
        let h = self.config.height as f64;
        let pet = match self.config.origin {
            Some((x, y)) => {
                let s = screen_of(&screens, &Rect { x, y, w: h, h });
                Pet::new(x, y, h, &s)
            }
            None => {
                let mut p = Pet::new(0.0, 0.0, h, &screens[0]);
                p.snap_to_corner(&screens[0]);
                p
            }
        };
        let screen = screen_of(&screens, &pet.rect);
        let clip = load_clip(&self.config, &self.state, clip_size(&pet, &screen));
        self.ui = Some(Ui {
            surface,
            screen,
            pet,
            clip,
            menu,
            tray,
            _window: window,
        });
        self.place(true);
        adopt_old_autostart();
        if self.config.ai_on && self.config.tools != config::Tools::default() {
            self.sync_hooks(); // 程式可能換了位置
        }
        self.relay.update(&self.config);
        self.sync_hotkey();
        // 有裝聊天：自己點開程式時打開聊天視窗；開機自動啟動時看設定（預設不打開）。只裝桌面寵物就不開視窗
        if self.comps.1 && (!self.login || self.config.chat_at_login) {
            self.open_chat();
        }
        // 舊版設的開機啟動沒有 --login，重新設一次
        if autostart_on() {
            set_autostart(true);
        }
        self.check(Instant::now());
        self.draw();
        let level = self.config.level;
        self.ui().surface.set_level(level);
        self.sync_menu();
    }

    /// 桌面寵物要不要顯示（有安裝而且沒關掉）
    fn pet_on(&self) -> bool {
        self.comps.0 && self.config.pet
    }

    /// 全域快捷鍵 ⌥Space／Alt+Space：打開聊天
    fn sync_hotkey(&mut self) {
        use global_hotkey::{
            GlobalHotKeyEvent, GlobalHotKeyManager,
            hotkey::{Code, HotKey, Modifiers},
        };
        let key: HotKey = self
            .config
            .hotkey_keys
            .parse()
            .unwrap_or_else(|_| HotKey::new(Some(Modifiers::ALT), Code::Space));
        if self.hotkeys.is_none() {
            let Ok(m) = GlobalHotKeyManager::new() else {
                return;
            };
            let proxy = self.proxy.clone();
            GlobalHotKeyEvent::set_event_handler(Some(move |e: GlobalHotKeyEvent| {
                if e.state == global_hotkey::HotKeyState::Pressed {
                    let _ = proxy.send_event(Event::Hotkey);
                }
            }));
            self.hotkeys = Some(m);
        }
        if let Some(m) = &self.hotkeys {
            if let Some(old) = self.hotkey_now.take() {
                let _ = m.unregister(old);
            }
            if self.comps.1 && self.config.hotkey {
                if m.register(key).is_ok() {
                    self.hotkey_now = Some(key);
                } else {
                    eprintln!("快捷鍵 {} 被別的程式用了", self.config.hotkey_keys);
                }
            }
        }
    }

    /// 打開聊天視窗（已經開著就叫到最前面）
    fn open_chat(&mut self) {
        self.open_chat_at(false);
    }

    /// `mini`：點人物打開的快速提問（像 Siri 一樣的半透明小視窗，出現在人物旁邊）
    fn open_chat_at(&mut self, mini: bool) {
        let Ok(exe) = std::env::current_exe() else {
            return;
        };
        let mut cmd = std::process::Command::new(exe);
        // 快速提問放在人物頭頂上方：告訴它人物的中線和頭頂（左上角原點；macOS 是點、Windows 是實際像素）
        if mini && self.config.quick_place == "center" {
            cmd.env("KINTOUN_QUICK_AT", "center");
        } else if mini && let Some(ui) = &self.ui {
            let r = &ui.pet.rect;
            cmd.env("KINTOUN_QUICK_AT", format!("{:.0},{:.0},{:.0}", r.x + r.w / 2.0, r.y, r.y + r.h));
        }
        if let Ok(mut c) = cmd
            .arg("--chat")
            .arg(if mini { "quick" } else { "" })
            .stdin(std::process::Stdio::null())
            .stdout(std::process::Stdio::null())
            .stderr(std::process::Stdio::null())
            .spawn()
        {
            thread::spawn(move || {
                let _ = c.wait(); // 不留殭屍程序
            });
        }
    }

    /// 從選單列圖示叫出快速提問：放在螢幕中間（像 Spotlight／Siri），不跟著人物
    fn open_quick_here(&self) {
        let Ok(exe) = std::env::current_exe() else {
            return;
        };
        if let Ok(mut c) = std::process::Command::new(exe)
            .args(["--chat", "quick"])
            .env("KINTOUN_QUICK_AT", "center")
            .stdin(std::process::Stdio::null())
            .stdout(std::process::Stdio::null())
            .stderr(std::process::Stdio::null())
            .spawn()
        {
            thread::spawn(move || {
                let _ = c.wait();
            });
        }
    }

    fn ui(&mut self) -> &mut Ui {
        self.ui.as_mut().expect("start() 之後才會呼叫")
    }

    fn sync_hooks(&mut self) {
        self.hook_errors = hooks::sync(self.config.ai_on, &self.config.tools);
    }

    fn sync_menu(&self) {
        let Some(ui) = &self.ui else { return };
        let who = self
            .config
            .active()
            .state(&self.state)
            .map_or(config::GOKU, |s| &s.character);
        let who = library::list()
            .into_iter()
            .find(|c| c.id == who)
            .map_or_else(String::new, |c| c.name);
        ui.menu.sync(&View {
            config: &self.config,
            who: &who,
            state: &self.state,
            forced: self.forced.as_deref(),
            autostart: autostart_on(),
        });
    }

    fn rebuild_menu(&mut self) {
        let m = AppMenu::new(&self.config, self.lang, self.update.as_deref(), self.comps);
        let tip = self.lang.t("Kumohane AI");
        let ui = self.ui();
        ui.tray.set_menu(Some(Box::new(m.menu.clone())));
        let _ = ui.tray.set_tooltip(Some(tip));
        ui.menu = m;
        self.sync_menu();
    }

    /// 螢幕、大小或動畫變了之後重新擺位置；`inside` = 超出螢幕就拉回來
    fn place(&mut self, inside: bool) {
        let (auto, config, state) = (self.config.auto_right, &self.config, &self.state);
        let ui = self.ui.as_mut().expect("已啟動");
        let screen = screen_of(&ui.surface.screens(), &ui.pet.rect);
        if screen.ui != ui.screen.ui {
            ui.pet.resize(ui.pet.height, &screen); // 換到縮放比例不同的螢幕
        }
        ui.screen = screen;
        let size = clip_size(&ui.pet, &screen);
        let who = config
            .active()
            .state(state)
            .map_or(config::GOKU, |s| s.character.as_str());
        if ui.clip.key != format!("{who}/{state}") || ui.clip.size != size {
            ui.clip = load_clip(config, state, size);
        }
        if inside {
            ui.pet.keep_inside(&screen);
        }
        if auto {
            ui.pet.align_right(&screen, ui.clip.body_right);
        }
    }

    fn save_origin(&mut self) {
        let r = self.ui().pet.rect;
        self.config.origin = Some((r.x, r.y));
        self.dirty = true;
    }

    fn save(&mut self) {
        if std::mem::take(&mut self.dirty)
            && let Err(e) = self.config.save()
        {
            eprintln!("設定存不進去：{e}");
        }
    }

    /// 說一句目前狀態的台詞；在背景畫，畫好才顯示
    fn say(&mut self) {
        if !self.config.talk || !self.pet_on() {
            return;
        }
        let Some(s) = self.config.active().state(&self.state) else {
            return;
        };
        let pool: Vec<&Line> = s.lines.iter().filter(|l| text::showable(&l.text)).collect();
        if pool.is_empty() {
            return;
        }
        let mut line = pool[random(pool.len())].clone();
        // 泡泡是深色玻璃：字色太暗（預設的黑字）就改成白字，不然看不到
        if text::dark(&line.color) {
            line.color = "#ffffff".into();
        }
        self.said += 1;
        let (id, kana, proxy) = (self.said, self.config.kana, self.proxy.clone());
        let s = self.ui().screen;
        thread::spawn(move || {
            let p = text::draw(&line, kana, (s.ui * s.px) as f32, TEXT_W);
            let _ = proxy.send_event(Event::Picture(id, p));
        });
    }

    fn facts(&self, now: Instant) -> Facts {
        use chrono::{Datelike, Timelike};
        let t = chrono::Local::now();
        let uses = |k| {
            self.config
                .active()
                .states
                .iter()
                .any(|s| s.when.contains(&k))
        };
        let app = uses(Trigger::App);
        Facts {
            ai_on: self.config.ai_on,
            ai: sessions::summary(&self.config),
            up: now - self.started,
            input_idle: platform::input_idle(),
            apps: if app && !self.config.active().front {
                platform::running_apps().into_iter().map(|a| a.0).collect()
            } else {
                vec![]
            },
            front: if app { platform::front_app() } else { None },
            weekday: t.weekday().num_days_from_monday() as u8,
            minute: (t.hour() * 60 + t.minute()) as u16,
            awake: self.awake_until.is_some_and(|u| now < u),
        }
    }

    /// 每秒一次：決定狀態、看螢幕有沒有變、存檔
    fn check(&mut self, now: Instant) {
        let f = self.facts(now);
        let busy = f.ai.act.is_some();
        let exists = |k: &&String| self.config.active().state(k).is_some();
        let next = match self.forced.as_ref().filter(exists) {
            Some(k) => k.clone(),
            None => engine::decide(self.config.active(), &f).to_owned(),
        };
        let talk = busy != self.was_busy && next != self.state;
        self.was_busy = busy;
        if next != self.state {
            self.state = next;
            self.place(false);
            if talk {
                self.say(); // AI 開始或做完時說一句
            }
            self.sync_menu();
        }
        // 解析度、縮放、螢幕數量改變
        if self.drag.is_none() {
            let ui = self.ui();
            if screen_of(&ui.surface.screens(), &ui.pet.rect) != ui.screen {
                self.place(true);
            }
        }
        self.save();
        // 已經在跑時再打開一次（點捷徑、點程式圖示）：打開聊天；聊天視窗要求開設定時寫的是 settings:區
        if let Ok(req) = fs::read_to_string(open_request()) {
            let _ = fs::remove_file(open_request());
            let req = req.trim();
            if let Some(area) = req.strip_prefix("settings:") {
                self.open_settings_at(area);
            } else if req == "quit" {
                self.quit_now = true;
            } else if req.starts_with("uninstall") {
                // App 已經在垃圾桶裡了：拿掉通知和開機啟動，然後結束
                #[cfg(target_os = "macos")]
                {
                    remove_traces();
                    self.uninstall = Some(req.ends_with(":wipe"));
                    self.quit_now = true;
                }
            } else if let Some(n) = req.strip_prefix("chat_font:").and_then(|n| n.parse::<u32>().ok()) {
                // 聊天視窗的選單「放大／縮小文字」
                let mut c = self.config.clone();
                c.chat_font = n;
                c.sanitize();
                self.apply(c);
            } else if self.comps.1 {
                self.open_chat();
            } else {
                self.open_settings_at("");
            }
        }
        self.report(&f);
        self.look_for_update(now);
    }

    /// 設定視窗開著時，告訴它現在的情況（有變才送）
    fn report(&mut self, f: &Facts) {
        if self.window.is_none() {
            return;
        }
        let state = self.state.clone();
        let errors = self
            .hook_errors
            .iter()
            .map(|(t, e)| (t.key().into(), e.clone()))
            .collect();
        let relay_error = self.relay.error.clone();
        let ui = self.ui();
        let screens = ui.surface.screens();
        let screen = screens.iter().position(|s| *s == ui.screen).unwrap_or(0);
        let (x, y) = ui.pet.fraction(&ui.screen);
        let mut busy: Vec<_> = f.ai.busy.iter().cloned().collect();
        busy.sort();
        let s = Status {
            state,
            autostart: autostart_on(),
            found: hooks::Tool::ALL
                .iter()
                .map(|t| (t.key().into(), t.found()))
                .collect(),
            busy,
            errors,
            relay_error,
            apps: platform::running_apps(),
            screen,
            x,
            y,
        };
        if self.sent.as_ref() != Some(&s) {
            if let Some(w) = &mut self.window {
                w.send(&ToSettings::Status(Box::new(s.clone())));
            }
            self.sent = Some(s);
        }
    }

    fn look_for_update(&mut self, now: Instant) {
        if !self.config.check_updates || self.update_at.is_some_and(|t| now - t < UPDATE_EVERY) {
            return;
        }
        self.update_at = Some(now);
        let proxy = self.proxy.clone();
        thread::spawn(move || {
            if let Ok(Some(v)) = update::check() {
                let _ = proxy.send_event(Event::Update(v));
            }
        });
    }

    fn draw(&mut self) {
        let t = self.started.elapsed().as_secs_f32();
        let alpha = self.bubble.as_ref().map_or(0.0, |b| {
            ((BUBBLE_FOR + BUBBLE_FADE - b.since.elapsed().as_secs_f32()) / BUBBLE_FADE).min(1.0)
        });
        if alpha <= 0.0 {
            self.bubble = None;
        }
        let bubble = self.bubble.as_ref().map(|b| (&b.picture, alpha, b.since.elapsed().as_secs_f32()));
        let ui = self.ui.as_ref().expect("已啟動");
        // 關掉桌面寵物：畫成全透明（點得穿），也不再跑動畫
        let opacity = if self.pet_on() {
            self.config.opacity as f32 / 100.0
        } else {
            0.0
        };
        let bubble = if self.pet_on() { bubble } else { None };
        let sleeping = self.state == "sleeping";
        let r = compose(
            &mut self.canvas,
            &ui.clip,
            (sleeping, opacity),
            &ui.pet,
            &ui.screen,
            bubble,
            t,
        );
        ui.surface
            .present(r, &self.canvas.px, self.canvas.w, self.canvas.h);
    }

    /// 滑鼠在身上才接收點擊，透明的地方（和影子）一律穿過去
    fn track_mouse(&mut self) {
        if self.drag.is_some() {
            return;
        }
        let ignore = self.config.click_through;
        let ui = self.ui.as_mut().expect("已啟動");
        let (x, y) = ui.surface.cursor();
        let (r, px) = (&ui.pet.rect, ui.screen.px);
        let on = !ignore && ui.clip.is_body((x - r.x) * px, (y - r.y) * px);
        ui.surface.set_click_through(!on);
    }

    fn poke(&mut self) {
        if self.state == "sleeping" && self.forced.is_none() {
            let now = Instant::now();
            self.awake_until = Some(now + Duration::from_secs(5)); // 被點醒一下
            self.check(now);
        }
        // 有裝聊天：點人物一律打開快速提問，取代舊的說話泡泡
        if self.comps.1 {
            return self.open_chat_at(true);
        }
        self.say();
    }

    fn mouse_move(&mut self) {
        let locked = self.config.locked;
        let Some(d) = &mut self.drag else { return };
        let ui = self.ui.as_mut().expect("已啟動");
        let (x, y) = ui.surface.cursor();
        let (dx, dy) = (x - d.cursor.0, y - d.cursor.1);
        if locked || (!d.moved && dx.hypot(dy) < 4.0 * ui.screen.ui) {
            return;
        }
        d.moved = true;
        (ui.pet.rect.x, ui.pet.rect.y) = (d.pet.0 + dx, d.pet.1 + dy);
        self.draw();
    }

    /// 換上新設定，只更新有變的部分
    fn apply(&mut self, new: Config) {
        let old = std::mem::replace(&mut self.config, new);
        if self.config == old {
            return;
        }
        self.dirty = true;
        if (self.config.ai_on, self.config.tools) != (old.ai_on, old.tools) {
            self.sync_hooks();
        }
        if (self.config.ai_on, &self.config.custom) != (old.ai_on, &old.custom) {
            self.relay.update(&self.config);
        }
        let c = self.config.clone();
        if c.height != old.height {
            let ui = self.ui();
            ui.pet.resize(c.height as f64, &ui.screen);
        }
        if self
            .forced
            .as_ref()
            .is_some_and(|k| c.active().state(k).is_none())
        {
            self.forced = None;
        }
        self.lang = Lang::pick(&c.lang);
        let moved = c.height != old.height || c.auto_right != old.auto_right;
        // 台詞正在顯示時改了文字或假名，直接收掉，不要留著舊的
        if c.profiles != old.profiles || c.kana != old.kana {
            self.bubble = None;
        }
        self.check(Instant::now());
        self.place(moved);
        self.save_origin();
        if (c.hotkey, &c.hotkey_keys) != (old.hotkey, &old.hotkey_keys) {
            self.sync_hotkey();
        }
        if c.level != old.level {
            self.ui().surface.set_level(c.level);
        }
        self.draw();
        if c.lang != old.lang || c.profiles != old.profiles || c.profile != old.profile || c.pet != old.pet {
            self.rebuild_menu();
        } else {
            self.sync_menu();
        }
    }

    fn open_settings(&mut self) {
        self.open_settings_at("");
    }

    /// `area`：「chat」「pet」或空的（首頁）
    fn open_settings_at(&mut self, area: &str) {
        let area = if ["chat", "pet"].contains(&area) { area } else { "" };
        if let Some(w) = &mut self.window {
            w.send(&ToSettings::Focus);
            w.send(&ToSettings::Area(area.into()));
            return;
        }
        let proxy = self.proxy.clone();
        match link::Window::open(move |m| {
            let _ = proxy.send_event(Event::Settings(m));
        }) {
            Ok(mut w) => {
                w.send(&ToSettings::Config(Box::new(self.config.clone())));
                w.send(&ToSettings::Area(area.into()));
                self.window = Some(w);
                self.sent = None;
                self.next_check = Instant::now(); // 馬上送目前狀態過去
            }
            Err(e) => eprintln!("設定視窗打不開：{e}"),
        }
    }

    fn hear(&mut self, m: Option<ToPet>) {
        match m {
            None => {
                self.window = None;
                self.sent = None;
            }
            Some(ToPet::Config(c)) => {
                let mut c = *c;
                c.sanitize();
                c.origin = self.config.origin; // 位置由這邊決定，設定視窗手上的可能是舊的
                self.apply(c);
            }
            Some(ToPet::Place { screen, x, y }) => {
                let ui = self.ui();
                let screens = ui.surface.screens();
                let Some(s) = screens.get(screen).copied() else {
                    return;
                };
                if s.ui != ui.screen.ui {
                    ui.pet.resize(ui.pet.height, &s);
                }
                ui.pet.place(&s, x, y);
                self.place(true);
                self.save_origin();
                self.draw();
            }
            Some(ToPet::Autostart(on)) => {
                set_autostart(on);
                self.sync_menu();
                self.sent = None;
            }
        }
    }

    fn act(&mut self, a: Action) {
        let mut c = self.config.clone();
        match a {
            Action::Level(l) => c.level = l,
            Action::Size(h) => c.height = h,
            Action::AutoRight => c.auto_right = !c.auto_right,
            Action::Corner => {
                let ui = self.ui();
                let main = ui.surface.screens()[0];
                ui.pet.resize(ui.pet.height, &main);
                ui.pet.snap_to_corner(&main);
                self.place(true);
                self.save_origin();
                self.draw();
            }
            Action::Follow => c.ai_on = !c.ai_on,
            Action::Claude => {
                c.tools.claude = !(c.ai_on && c.tools.claude);
                c.ai_on |= c.tools.claude;
            }
            Action::Force(s) => {
                self.forced = s;
                self.check(Instant::now());
                self.draw();
            }
            Action::Talk => c.talk = !c.talk,
            Action::Autostart => set_autostart(!autostart_on()),
            Action::Settings => self.open_settings(),
            Action::Chat => self.open_chat(),
            Action::Pet => c.pet = !c.pet,
            Action::Hotkey => c.hotkey = !c.hotkey,
            Action::Update => {
                let _ = open::that_detached(format!("{}/releases/latest", update::REPO));
            }
            Action::Quit => unreachable!("在 user_event 處理"),
        }
        c.origin = self.config.origin;
        self.apply(c);
        if let Some(w) = &mut self.window {
            w.send(&ToSettings::Config(Box::new(self.config.clone())));
        }
        self.sync_menu();
    }
}

impl ApplicationHandler<Event> for App {
    fn resumed(&mut self, el: &ActiveEventLoop) {
        if self.ui.is_none() {
            self.start(el);
        }
    }

    fn new_events(&mut self, el: &ActiveEventLoop, _: StartCause) {
        if self.ui.is_none() {
            return;
        }
        let now = Instant::now();
        if now >= self.next_check {
            self.next_check = now + CHECK_EVERY;
            self.check(now);
            if self.quit_now {
                el.exit();
                return;
            }
        }
        if now >= self.next_frame {
            let visible = self.pet_on() && self.ui().surface.visible();
            if visible {
                self.ui().clip.advance();
                self.track_mouse();
                self.draw();
            }
            let ms = if visible {
                self.ui().clip.frame_ms()
            } else {
                250
            };
            // 以上一格的時間累加，速度才不會被畫圖時間拖慢；落後太多就重新對時
            let step = Duration::from_millis(ms.clamp(16, 250) as u64);
            self.next_frame = (self.next_frame + step).max(now);
        }
        el.set_control_flow(ControlFlow::WaitUntil(self.next_frame.min(self.next_check)));
    }

    fn user_event(&mut self, el: &ActiveEventLoop, e: Event) {
        let Some(ui) = &self.ui else { return };
        match e {
            Event::Tray(TrayIconEvent::Click {
                button: TrayButton::Left,
                button_state: MouseButtonState::Up,
                ..
            }) if self.comps.1 => self.open_quick_here(),
            Event::Tray(_) => {}
            Event::Menu(e) => match ui.menu.action(&e.id) {
                Some(Action::Quit) => el.exit(),
                Some(a) => self.act(a),
                None => {}
            },
            Event::Picture(id, picture) => {
                if id == self.said {
                    self.bubble = Some(Bubble {
                        picture,
                        since: Instant::now(),
                    });
                    self.draw();
                }
            }
            Event::Settings(m) => self.hear(m),
            Event::Update(v) => {
                self.update = Some(v);
                self.rebuild_menu();
            }
            Event::Hotkey => self.open_chat(),
        }
    }

    fn window_event(&mut self, el: &ActiveEventLoop, _: WindowId, e: WindowEvent) {
        if self.ui.is_none() {
            return;
        }
        match e {
            WindowEvent::CloseRequested => el.exit(),
            WindowEvent::CursorMoved { .. } => self.mouse_move(),
            WindowEvent::MouseInput {
                state: ElementState::Pressed,
                button: MouseButton::Left,
                ..
            } => {
                let ui = self.ui();
                let (cursor, pet) = (ui.surface.cursor(), (ui.pet.rect.x, ui.pet.rect.y));
                self.drag = Some(Drag {
                    cursor,
                    pet,
                    moved: false,
                });
            }
            WindowEvent::MouseInput {
                state: ElementState::Released,
                button: MouseButton::Left,
                ..
            } => {
                match self.drag.take() {
                    Some(Drag { moved: true, .. }) => {
                        let auto = self.config.auto_right;
                        self.place(auto);
                        self.save_origin();
                    }
                    Some(_) => self.poke(),
                    None => {}
                }
                if self.config.level == Level::Bottom {
                    self.ui().surface.set_level(Level::Bottom); // 點擊會把視窗往上帶，放回去
                }
                self.draw();
            }
            WindowEvent::MouseInput {
                state: ElementState::Pressed,
                button: MouseButton::Right,
                ..
            } => {
                self.sync_menu();
                let ui = self.ui();
                ui.surface.popup(&ui.menu.menu);
            }
            _ => {}
        }
    }

    fn exiting(&mut self, _: &ActiveEventLoop) {
        if self.ui.is_some() {
            self.save_origin();
            self.save();
        }
        self.window = None;
    }
}

fn autostart() -> Option<auto_launch::AutoLaunch> {
    let exe = std::env::current_exe().ok()?;
    let mut b = auto_launch::AutoLaunchBuilder::new();
    // Windows 的路徑可能有空白，要加引號
    let path = if cfg!(windows) {
        format!("\"{}\"", exe.display())
    } else {
        exe.display().to_string()
    };
    b.set_app_name("KumohaneAI").set_app_path(&path).set_args(&["--login"]);
    #[cfg(target_os = "macos")]
    b.set_use_launch_agent(true);
    b.build().ok()
}

/// 3.0.0 以前叫筋斗雲：開機啟動用的名字是 Kintoun、指向舊的程式。
/// 舊的有開就關掉，改用新的名字和新的程式位置開起來
fn adopt_old_autostart() {
    let mut b = auto_launch::AutoLaunchBuilder::new();
    b.set_app_name("Kintoun").set_app_path("kintoun").set_args(&["--login"]);
    #[cfg(target_os = "macos")]
    b.set_use_launch_agent(true);
    let Ok(old) = b.build() else { return };
    if old.is_enabled().unwrap_or(false) && old.disable().is_ok() {
        set_autostart(true);
    }
}

/// 解除安裝時拿掉留在別處的東西，避免 AI 工具和系統之後一直找不到程式
#[cfg(target_os = "macos")]
fn remove_traces() {
    hooks::sync(false, &config::Tools::default());
    set_autostart(false);
}

fn autostart_on() -> bool {
    autostart()
        .and_then(|a| a.is_enabled().ok())
        .unwrap_or(false)
}

fn set_autostart(on: bool) {
    if let Some(a) = autostart()
        && let Err(e) = if on { a.enable() } else { a.disable() }
    {
        eprintln!("開機自動啟動設定失敗：{e}");
    }
}

/// 不開視窗，把某個狀態的某一格存成 WebP：`--snapshot 檔名 狀態 格數 大小 [台詞]`
fn snapshot(a: &[String]) -> Option<()> {
    let [out, state, frame, size, rest @ ..] = a else {
        return None;
    };
    let size: f64 = size.parse().ok()?;
    let s = Screen {
        work: Rect {
            x: 0.0,
            y: 0.0,
            w: 4000.0,
            h: 4000.0,
        },
        ui: 1.0,
        px: 2.0,
    };
    let pet = Pet::new(1000.0, 1000.0, size, &s);
    let mut clip = load_clip(&Config::default(), state, clip_size(&pet, &s));
    let mut ms = 0;
    for _ in 0..frame.parse().ok()? {
        ms += clip.frame_ms();
        clip.advance();
    }
    let picture = rest.first().map(|t| {
        let line = Line {
            text: t.replace("\\n", "\n"),
            color: "#ffffff".into(),
            ..Line::default()
        };
        text::draw(&line, true, 2.0, TEXT_W)
    });
    let mut c = Canvas::new();
    let age = std::env::var("KINTOUN_BUBBLE_AGE").ok().and_then(|v| v.parse().ok()).unwrap_or(1.0);
    let bubble = picture.as_ref().map(|p| (p, 1.0, age));
    compose(
        &mut c,
        &clip,
        (state == "sleeping", 1.0),
        &pet,
        &s,
        bubble,
        ms as f32 / 1000.0,
    );
    for p in c.px.as_chunks_mut::<4>().0 {
        let a = p[3].max(1) as u32;
        let un = |v: u8| (v as u32 * 255 / a).min(255) as u8;
        (p[0], p[1], p[2]) = (un(p[2]), un(p[1]), un(p[0]));
    }
    let f = fs::File::create(out).ok()?;
    image_webp::WebPEncoder::new(std::io::BufWriter::new(f))
        .encode(&c.px, c.w as u32, c.h as u32, image_webp::ColorType::Rgba8)
        .ok()
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let arg = |i: usize| args.get(i).map_or("", String::as_str);
    match arg(0) {
        // AI 工具的通知：記下狀態就結束
        "--state" => {
            let from = if arg(2) == "--from" { arg(3) } else { "" };
            return sessions::report(arg(1), from);
        }
        // 1.0 版裝的通知長這樣，要繼續能用
        "--claude-state" => return sessions::report(arg(1), "claude"),
        // 解除安裝前呼叫，避免 AI 工具之後一直找不到程式
        "--remove-hooks" => {
            let failed = hooks::sync(false, &config::Tools::default());
            std::process::exit(i32::from(!failed.is_empty()));
        }
        // 用指令解除安裝：--uninstall [--wipe]
        #[cfg(target_os = "macos")]
        "--uninstall" => match uninstall::remove_app("Kumohane AI") {
            Ok(true) => {
                remove_traces();
                return uninstall::finish(arg(1) == "--wipe");
            }
            Ok(false) => std::process::exit(1),
            Err(e) => {
                eprintln!("{e}");
                std::process::exit(1);
            }
        },
        "--settings" => return settings_window::run(true, ""),
        "--chat" => return chat::run(arg(1)),
        "--perm-mcp" => return chat::approve::serve(arg(1), arg(2)),
        // 開發用：沒有寵物也能打開，直接讀寫設定檔
        "--settings-alone" => return settings_window::run(false, arg(1)),
        "--snapshot" => {
            if snapshot(&args[1..]).is_none() {
                eprintln!("用法：--snapshot 檔名 狀態 格數 大小 [台詞]");
                std::process::exit(2);
            }
            return;
        }
        _ => {}
    }

    // 已經有一隻在跑就不要再開，改成打開設定
    let _ = fs::create_dir_all(config::dir());
    let lock = fs::File::create(config::dir().join("lock"));
    if lock
        .as_ref()
        .is_ok_and(|f| matches!(f.try_lock(), Err(fs::TryLockError::WouldBlock)))
    {
        let _ = fs::write(open_request(), "");
        return;
    }

    let _ = fs::remove_file(open_request());
    let el = platform::event_loop::<Event>();
    let mut app = App::new(el.create_proxy());
    el.run_app(&mut app).expect("事件迴圈異常結束");
    #[cfg(target_os = "macos")]
    if let Some(wipe) = app.uninstall {
        uninstall::finish(wipe);
    }
}
