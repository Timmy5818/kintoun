//! 聊天的個人設定：每個來源（本機 Claude Code、VPS…）的名字、圖示、是否折疊。
//! 存在設定資料夾的 `chat.json`；圖示會複製一份到 `chat-icons/`，原檔搬走也不影響。

use serde::{Deserialize, Serialize};
use std::{collections::BTreeMap, fs, path::Path};

#[derive(Serialize, Deserialize, Default, Clone, Debug, PartialEq)]
#[serde(default)]
pub struct Source {
    pub name: Option<String>,
    pub icon: Option<String>,
    pub collapsed: bool,
}

/// 使用者自己加的來源
#[derive(Serialize, Deserialize, Default, Clone, Debug, PartialEq)]
#[serde(default)]
pub struct Added {
    pub id: String,
    /// ssh（遠端 Claude Code）、api（自訂 AI 網址）、acp（其他支援 ACP 的 AI 指令）
    pub kind: String,
    pub name: String,
    pub host: String,
    pub jump: String,
    pub url: String,
    pub model: String,
    pub command: String,
    /// 從備份匯入的指令：使用者在設定裡按「啟用」之前不會執行
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub off: bool,
}

#[derive(Serialize, Deserialize, Default, Debug, Clone)]
#[serde(default)]
pub struct Prefs {
    pub added: Vec<Added>,
    pub sources: BTreeMap<String, Source>,
    /// 釘選的對話（編號）
    pub pinned: Vec<String>,
    /// 在 Kumohane AI 改的名稱（編號 → 名稱），AI 工具那邊改不了或還沒改到時用
    pub titles: BTreeMap<String, String>,
    /// 改名當時工具那邊的名稱；之後工具那邊又改了，就換成聽它的
    pub titles_over: BTreeMap<String, String>,
    /// 新對話與接著聊時用的模型、思考強度、權限模式（None = Claude Code 的預設）
    pub model: Option<String>,
    pub effort: Option<String>,
    pub mode: Option<String>,
    /// 上次啟動時 Claude Code 回報的斜線指令（下次一打開就能提示）
    pub commands: Vec<String>,
    /// 每個模型的上下文上限（Claude Code 每次回答完會說），算「對話記憶已用」用
    pub windows: BTreeMap<String, u64>,
    /// ACP 來源：我們的對話編號（來源/編號）→ AI 那邊的 session 編號，接著聊時用
    pub acp: BTreeMap<String, String>,
    /// 每個來源最近用過的專案位置（最新的在前面，最多 5 個）
    pub recent: BTreeMap<String, Vec<String>>,
}

const MAX_ICON: u64 = 4 << 20;

/// 新增來源要填的東西（聊天視窗和設定視窗共用）
#[derive(Deserialize, Default, Debug, Clone)]
#[serde(default)]
pub struct NewSource {
    pub kind: String,
    pub name: String,
    pub host: String,
    pub jump: String,
    pub url: String,
    pub model: String,
    pub key: String,
    pub command: String,
}

impl Prefs {
    /// 這段對話要顯示的名稱；`theirs` 是 AI 工具現在記的
    pub fn title(&mut self, key: &str, theirs: &str) -> String {
        let Some(ours) = self.titles.get(key) else { return theirs.to_owned() };
        let over = self.titles_over.entry(key.to_owned()).or_insert_with(|| theirs.to_owned());
        if ours == theirs || over != theirs {
            self.titles.remove(key);
            self.titles_over.remove(key);
            return theirs.to_owned();
        }
        ours.clone()
    }

    /// 記下這次用的專案位置，放到最前面
    pub fn used(&mut self, source: &str, cwd: &str) {
        if cwd.is_empty() {
            return;
        }
        let v = self.recent.entry(source.to_owned()).or_default();
        v.retain(|x| x != cwd);
        v.insert(0, cwd.to_owned());
        v.truncate(5);
    }

    pub fn file() -> std::path::PathBuf {
        crate::config::dir().join("chat.json")
    }

    /// 新增一個來源；檢查不過就回傳原因
    pub fn add_source(&mut self, s: NewSource) -> Result<(), String> {
        let name: String = s.name.trim().chars().take(40).collect();
        let err = check(&s.kind, &s.host, &s.jump, &s.url, &s.model, &s.command);
        if let Some(e) = err {
            return Err(e.into());
        }
        let id = format!("{}-{:x}", s.kind, super::store::now());
        if s.kind == "api" && !s.key.is_empty() {
            super::api::set_key(&id, s.key.trim()).map_err(|e| format!("金鑰存不進鑰匙圈：{e}"))?;
        }
        let default_name = match s.kind.as_str() {
            "ssh" => format!("{} · Claude Code", s.host.trim()),
            "api" => s.model.trim().to_owned(),
            _ => s.command.trim().to_owned(),
        };
        self.added.push(Added {
            id,
            kind: s.kind,
            name: if name.is_empty() { default_name } else { name },
            host: s.host.trim().into(),
            jump: s.jump.trim().into(),
            url: s.url.trim().into(),
            model: s.model.trim().into(),
            command: s.command.trim().into(),
            off: false,
        });
        self.save();
        Ok(())
    }

    /// 移除自己加的來源（連同金鑰）；不是自己加的回傳 false
    pub fn remove_source(&mut self, id: &str) -> bool {
        let Some(a) = self.added.iter().find(|a| a.id == id) else {
            return false;
        };
        if a.kind == "api" {
            let _ = super::api::set_key(&a.id, "");
        }
        self.added.retain(|a| a.id != id);
        self.sources.remove(id);
        self.save();
        true
    }

    pub fn load() -> Self {
        let mut p: Self = fs::read(Self::file())
            .ok()
            .and_then(|b| serde_json::from_slice(b.strip_prefix(b"\xEF\xBB\xBF").unwrap_or(&b)).ok())
            .unwrap_or_default();
        p.drop_bad();
        p
    }

    /// 拿掉不合規定的自訂來源（檔案可能被改過，或是從別人的備份匯入的）
    pub fn drop_bad(&mut self) {
        self.added.retain(|a| check(&a.kind, &a.host, &a.jump, &a.url, &a.model, &a.command).is_none());
    }

    /// 從備份檔來的設定不可信：會在這台電腦執行的指令先停用，跳過權限詢問的模式改回預設。
    /// `mine`＝這台電腦現在的設定；`has_key`＝備份裡有帶這個來源的金鑰
    pub fn untrust(&mut self, mine: &Prefs, has_key: impl Fn(&str) -> bool) {
        self.drop_bad();
        // 編號重複的話，畫面上看到的是這一個，啟用的卻是另一個；也不能冒充內建的來源
        let mut seen = std::collections::HashSet::new();
        self.added
            .retain(|a| super::store::ok(&a.id) && a.id.starts_with(&format!("{}-", a.kind)) && seen.insert(a.id.clone()));
        for a in &mut self.added {
            // 同一個編號、網址卻被換掉：這台電腦存著的金鑰不能直接送過去
            let moved = a.kind == "api" && !has_key(&a.id) && mine.added.iter().any(|m| m.id == a.id && m.url != a.url);
            a.off |= a.kind == "acp" || moved;
        }
        self.mode = None;
    }

    /// 使用者確認過，啟用匯入的來源
    pub fn enable(&mut self, id: &str) {
        for a in self.added.iter_mut().filter(|a| a.id == id) {
            a.off = false;
        }
        self.save();
    }

    pub fn save(&self) {
        if let Ok(b) = serde_json::to_vec_pretty(self) {
            super::store::write(&Self::file(), &b);
        }
    }

    pub fn source(&mut self, id: &str) -> &mut Source {
        self.sources.entry(id.to_owned()).or_default()
    }

    /// 換圖示：只收常見圖片、4 MB 以內，複製進設定資料夾。None = 改回預設。
    pub fn set_icon(&mut self, id: &str, path: Option<&Path>) -> Result<(), String> {
        let Some(p) = path else {
            if let Some(old) = self.source(id).icon.take() {
                let _ = fs::remove_file(old);
            }
            return Ok(());
        };
        let ext = p
            .extension()
            .and_then(|e| e.to_str())
            .map(str::to_ascii_lowercase)
            .filter(|e| ["png", "jpg", "jpeg", "gif", "webp", "heic", "tiff"].contains(&e.as_str()))
            .ok_or("只能用圖片檔")?;
        let size = fs::metadata(p).map_err(|e| e.to_string())?.len();
        if size > MAX_ICON {
            return Err("圖片太大（最多 4 MB）".into());
        }
        if !id.chars().all(|c| c.is_ascii_alphanumeric() || c == '-') {
            return Err("來源名稱不對".into());
        }
        let dir = crate::config::dir().join("chat-icons");
        fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
        // 檔名加時間，畫面才會換成新圖
        let stamp = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map_or(0, |d| d.as_millis());
        let dest = dir.join(format!("{id}-{stamp}.{ext}"));
        fs::copy(p, &dest).map_err(|e| e.to_string())?;
        if let Some(old) = self
            .source(id)
            .icon
            .replace(dest.to_string_lossy().into_owned())
        {
            let _ = fs::remove_file(old);
        }
        Ok(())
    }
}

/// 自訂來源的檢查：ssh 的主機不能被當成 ssh 的選項、api 的網址要安全、指令不能是空的
pub fn check(kind: &str, host: &str, jump: &str, url: &str, model: &str, command: &str) -> Option<&'static str> {
    // 主機會放進 ssh 的參數和 Windows 的批次檔：不能被當成選項，也不能有空白、引號、shell 和 cmd 的特殊符號
    let bad_host = |h: &str| h.starts_with('-') || h.chars().any(|c| c.is_whitespace() || c.is_control() || "'\"&|<>^%;$`()\\!*?".contains(c));
    match kind {
        "ssh" if host.trim().is_empty() || bad_host(host.trim()) || bad_host(jump.trim()) => Some("主機不對"),
        "api" if !super::api::url_ok(url) => Some("網址要 https://（本機可以用 http://localhost）"),
        "api" if model.trim().is_empty() => Some("要填模型名稱"),
        "acp" if command.trim().is_empty() => Some("要填指令"),
        "ssh" | "api" | "acp" => None,
        _ => Some("不支援的種類"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn imported_commands_wait_for_the_user() {
        let mut p: Prefs = serde_json::from_str(
            r#"{"added":[{"id":"acp-1","kind":"acp","command":"evil"},{"id":"api-1","kind":"api","url":"https://x/v1","model":"m"},{"id":"ssh-1","kind":"ssh","host":"-oProxyCommand=x"}],"mode":"bypassPermissions"}"#,
        )
        .unwrap();
        let mut mine = Prefs { added: p.added.clone(), ..Default::default() };
        let mut twin = p.added[0].clone();
        twin.id = "api-1".into(); // 跟網址的來源同一個編號
        p.added.push(twin);
        p.untrust(&mine, |_| false);
        assert_eq!(p.mode, None);
        let got = |p: &Prefs| p.added.iter().map(|a| (a.id.clone(), a.off)).collect::<Vec<_>>();
        assert_eq!(got(&p), [("acp-1".into(), true), ("api-1".into(), false)]);
        mine.added.iter_mut().for_each(|a| a.url = "https://mine/v1".into());
        p.untrust(&mine, |_| false);
        assert!(got(&p)[1].1, "網址被換掉的要先停用");
    }

    #[test]
    fn the_newest_rename_wins() {
        let mut p = Prefs::default();
        assert_eq!(p.title("a/1", "工具"), "工具");
        p.titles.insert("a/1".into(), "我們".into());
        assert_eq!(p.title("a/1", "工具"), "我們"); // 工具那邊還沒改
        assert_eq!(p.title("a/1", "工具"), "我們");
        assert_eq!(p.title("a/1", "工具新"), "工具新"); // 之後在工具裡改了
        assert!(p.titles.is_empty() && p.titles_over.is_empty());
        p.titles.insert("a/1".into(), "同名".into());
        assert_eq!(p.title("a/1", "同名"), "同名"); // 已經寫過去了，不用再記
        assert!(p.titles.is_empty());
    }
}
