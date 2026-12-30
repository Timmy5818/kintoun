//! 選單：圖示列和右鍵共用同一份。設定檔或語言一變就重新建立。

use crate::{
    config::{Config, Level},
    i18n::Lang,
};
use tray_icon::menu::{
    CheckMenuItem, IsMenuItem, Menu, MenuId, MenuItem, PredefinedMenuItem, Submenu,
};

#[derive(Clone, PartialEq, Debug)]
pub enum Action {
    Level(Level),
    Size(u32),
    AutoRight,
    Corner,
    Follow,
    Claude,
    Force(Option<String>),
    Talk,
    Autostart,
    Settings,
    Chat,
    Pet,
    Hotkey,
    Update,
    Quit,
}

/// 畫選單時需要知道的目前狀況
pub struct View<'a> {
    pub config: &'a Config,
    /// 目前人物的名字
    pub who: &'a str,
    pub state: &'a str,
    pub forced: Option<&'a str>,
    pub autostart: bool,
}

impl View<'_> {
    fn checked(&self, a: &Action) -> bool {
        let c = self.config;
        match a {
            Action::Level(l) => c.level == *l,
            Action::Size(h) => c.height == *h,
            Action::AutoRight => c.auto_right,
            Action::Follow => c.ai_on,
            Action::Claude => c.ai_on && c.tools.claude,
            Action::Force(f) => self.forced == f.as_deref(),
            Action::Talk => c.talk,
            Action::Autostart => self.autostart,
            Action::Pet => c.pet,
            Action::Hotkey => c.hotkey,
            Action::Corner | Action::Settings | Action::Chat | Action::Update | Action::Quit => {
                false
            }
        }
    }
}

pub fn state_name(c: &Config, lang: Lang, key: &str) -> String {
    let own = c
        .active()
        .state(key)
        .map(|s| s.name.clone())
        .filter(|n| !n.is_empty());
    own.or_else(|| lang.state(key).map(str::to_owned))
        .unwrap_or_else(|| key.to_owned())
}

pub struct AppMenu {
    pub menu: Menu,
    lang: Lang,
    head: MenuItem,
    checks: Vec<(CheckMenuItem, Action)>,
    plain: Vec<(MenuId, Action)>,
}

impl AppMenu {
    /// `comps`：安裝了哪些元件（桌面寵物, AI 聊天）；沒裝的選項不出現
    pub fn new(c: &Config, lang: Lang, update: Option<&str>, comps: (bool, bool)) -> Self {
        let mut m = AppMenu {
            menu: Menu::new(),
            lang,
            head: MenuItem::new("", false, None),
            checks: vec![],
            plain: vec![],
        };
        let t = |s| lang.t(s);
        let levels = [
            "最上層（蓋住所有視窗）",
            "一般視窗（會被蓋住）",
            "最底層（貼在桌面上）",
        ];
        let level = m.submenu(
            t("顯示層級"),
            levels
                .into_iter()
                .zip(Level::ALL)
                .map(|(n, l)| (t(n).to_owned(), Action::Level(l))),
        );
        let sizes = [("小", 140), ("中", 200), ("大", 280), ("特大", 360)];
        let size = m.submenu(
            t("大小"),
            sizes.map(|(n, h)| (format!("{} ({h})", t(n)), Action::Size(h))),
        );
        let mut states = vec![(t("自動").to_owned(), Action::Force(None))];
        states.extend(c.active().states.iter().map(|s| {
            (
                state_name(c, lang, &s.key),
                Action::Force(Some(s.key.clone())),
            )
        }));
        let force = m.submenu(t("手動指定狀態"), states);
        let right = m.check(t("自動置右"), Action::AutoRight);
        let corner = m.item(t("回到右下角"), Action::Corner);
        let follow = m.check(t("跟著 Claude Code 自動切換狀態"), Action::Follow);
        let claude = m.check(t("連動 Claude Code（安裝通知）"), Action::Claude);
        let talk = m.check(t("點一下會說話"), Action::Talk);
        let auto = m.check(t("開機自動啟動"), Action::Autostart);
        let settings = m.item(t("設定…"), Action::Settings);
        let chat = m.item(t("開啟聊天…"), Action::Chat);
        let pet = m.check(t("顯示桌面寵物"), Action::Pet);
        let hotkey = m.check(t("快捷鍵 ⌥Space 打開聊天"), Action::Hotkey);
        let version = match update {
            Some(v) => m.item(&format!("{} {v}…", t("有新版本")), Action::Update),
            None => MenuItem::new(
                format!("{} {}", t("版本"), env!("CARGO_PKG_VERSION")),
                false,
                None,
            ),
        };
        let quit = m.item(t("結束"), Action::Quit);
        let line = PredefinedMenuItem::separator;
        let (a, b, d, e) = (line(), line(), line(), line());
        let (has_pet, has_chat) = comps;
        // 桌面寵物關掉時，它的選項都不顯示，只留「顯示桌面寵物」可以再打開
        let pet_on = has_pet && c.pet;
        let mut items: Vec<&dyn IsMenuItem> = vec![];
        if pet_on {
            items.extend([&m.head as &dyn IsMenuItem, &a]);
        }
        if has_chat {
            items.extend([&chat as &dyn IsMenuItem, &hotkey]);
        }
        if has_pet && (has_chat || !pet_on) {
            items.push(&pet);
        }
        if has_chat || (has_pet && !pet_on) {
            items.push(&e);
        }
        if pet_on {
            items.extend([
                &level as &dyn IsMenuItem,
                &size,
                &right,
                &corner,
                &b,
                &follow,
                &claude,
                &force,
                &talk,
            ]);
        }
        items.extend([&auto as &dyn IsMenuItem, &d, &settings, &version, &quit]);
        m.menu.append_items(&items).expect("建立選單失敗");
        m
    }

    fn check(&mut self, title: &str, a: Action) -> CheckMenuItem {
        let it = CheckMenuItem::new(escape(title), true, false, None);
        self.checks.push((it.clone(), a));
        it
    }

    fn item(&mut self, title: &str, a: Action) -> MenuItem {
        let it = MenuItem::new(escape(title), true, None);
        self.plain.push((it.id().clone(), a));
        it
    }

    fn submenu(
        &mut self,
        title: &str,
        items: impl IntoIterator<Item = (String, Action)>,
    ) -> Submenu {
        let sub = Submenu::new(escape(title), true);
        for (t, a) in items {
            sub.append(&self.check(&t, a)).expect("建立選單失敗");
        }
        sub
    }

    pub fn action(&self, id: &MenuId) -> Option<Action> {
        let mut checks = self.checks.iter().map(|(i, a)| (i.id(), a));
        let mut plain = self.plain.iter().map(|(i, a)| (i, a));
        checks
            .find(|(i, _)| *i == id)
            .or_else(|| plain.find(|(i, _)| *i == id))
            .map(|(_, a)| a.clone())
    }

    /// 讓打勾與標題跟實際設定一致（系統點擊時會自己翻轉打勾，所以每次都要重設）
    pub fn sync(&self, v: &View) {
        let pin = if v.forced.is_some() {
            self.lang.t("（手動）")
        } else {
            ""
        };
        let name = state_name(v.config, self.lang, v.state);
        // 內建人物的名字跟著語言（Goku）；自己匯入的照原名
        let who = crate::library::builtin_name(v.who).map_or(v.who, |n| self.lang.t(n));
        self.head.set_text(escape(&format!("{who}　{name}{pin}")));
        for (item, a) in &self.checks {
            item.set_checked(v.checked(a));
        }
    }
}

/// 選單裡的 & 是快速鍵記號，要寫兩個才會顯示
fn escape(s: &str) -> String {
    s.replace('&', "&&")
}

// macOS 的選單只能在主執行緒建立，測試跑不了
#[cfg(all(test, windows))]
mod tests {
    use super::*;

    fn has(m: &AppMenu, a: &Action) -> bool {
        let id = m
            .plain
            .iter()
            .map(|(i, x)| (i, x))
            .chain(m.checks.iter().map(|(i, x)| (i.id(), x)))
            .find(|(_, x)| *x == a)
            .map(|(i, _)| i.clone());
        m.menu.items().iter().any(|i| Some(i.id()) == id.as_ref())
    }

    #[test]
    fn pet_items_hide_when_pet_is_off() {
        let mut c = Config::default();
        let build = |c: &Config, comps| AppMenu::new(c, Lang::pick("zh"), None, comps);
        let pet = [Action::AutoRight, Action::Corner, Action::Follow, Action::Claude, Action::Talk];
        let on = build(&c, (true, true));
        assert!(pet.iter().chain([&Action::Pet]).all(|a| has(&on, a)));
        c.pet = false;
        for comps in [(true, true), (true, false)] {
            let off = build(&c, comps);
            assert!(!pet.iter().any(|a| has(&off, a)));
            assert!([Action::Pet, Action::Settings, Action::Quit].iter().all(|a| has(&off, a)));
        }
    }
}
