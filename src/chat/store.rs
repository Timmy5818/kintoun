//! 我們自己存的對話紀錄：給沒有可讀紀錄檔的來源用（agy、Copilot 走 ACP，自訂 AI 網址）。
//! 一個對話一個 JSON 檔，放在設定資料夾的 `chats/<來源>/<編號>.json`。

use super::history::Item;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::{fs, path::PathBuf};

#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(default)]
pub struct Log {
    pub title: String,
    pub cwd: String,
    pub time: i64,
    /// 和 history::load 一樣的格式
    pub messages: Vec<Value>,
}

pub(crate) fn ok(s: &str) -> bool {
    !s.is_empty()
        && s.len() < 120
        && s.chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_')
}

pub(crate) fn dir(source: &str) -> Option<PathBuf> {
    ok(source).then(|| crate::config::dir().join("chats").join(source))
}

fn file(source: &str, id: &str) -> Option<PathBuf> {
    ok(id).then(|| dir(source).map(|d| d.join(format!("{id}.json"))))?
}

pub fn now() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_millis() as i64)
}

pub fn load(source: &str, id: &str) -> Option<Log> {
    serde_json::from_slice(&fs::read(file(source, id)?).ok()?).ok()
}

pub fn save(source: &str, id: &str, log: &Log) {
    let Some(f) = file(source, id) else { return };
    if let Some(d) = f.parent() {
        let _ = fs::create_dir_all(d);
    }
    if let Ok(b) = serde_json::to_vec(log) {
        let tmp = f.with_extension("json.tmp");
        if fs::write(&tmp, b).is_ok() {
            let _ = fs::rename(tmp, f);
        }
    }
}

pub fn remove(source: &str, id: &str) -> bool {
    file(source, id).is_some_and(|f| to_bin(&f))
}

pub fn list(source: &str) -> Vec<Item> {
    let Some(d) = dir(source) else { return vec![] };
    let mut v: Vec<Item> = fs::read_dir(d)
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|e| {
            let p = e.path();
            let id = p.file_stem()?.to_str()?.to_owned();
            if p.extension()? != "json" {
                return None;
            }
            let log: Log = serde_json::from_slice(&fs::read(&p).ok()?).ok()?;
            Some(Item {
                id,
                title: log.title,
                cwd: log.cwd,
                time: log.time,
            })
        })
        .collect();
    v.sort_by_key(|i| std::cmp::Reverse(i.time));
    v
}

/// AI 工具自己存的對話清單（agy、Copilot 在終端機聊的），上次問到的先記著：
/// 打開聊天視窗馬上有東西看，快速提問和設定視窗也不用等
fn listed_file(source: &str) -> Option<PathBuf> {
    ok(source).then(|| crate::config::dir().join("chat-lists").join(format!("{source}.json")))
}

pub fn listed(source: &str) -> Vec<Item> {
    listed_file(source)
        .and_then(|f| fs::read(f).ok())
        .and_then(|b| serde_json::from_slice(&b).ok())
        .unwrap_or_default()
}

pub fn set_listed(source: &str, items: &[Item]) {
    let Some(f) = listed_file(source) else { return };
    if let (Some(d), Ok(b)) = (f.parent(), serde_json::to_vec(items)) {
        let _ = fs::create_dir_all(d).and_then(|()| fs::write(&f, b));
    }
}

/// 新的對話編號
pub fn new_id() -> String {
    format!("k{:x}{:04x}", now(), std::process::id() & 0xffff)
}

/// 移到垃圾桶（資源回收筒）。macOS 不用套件預設的「請 Finder 刪」：那會跳出控制 Finder 的權限詢問，沒按之前整個視窗卡住
pub fn to_bin(f: &std::path::Path) -> bool {
    #[allow(unused_mut)]
    let mut t = trash::TrashContext::default();
    #[cfg(target_os = "macos")]
    trash::macos::TrashContextExtMacos::set_delete_method(&mut t, trash::macos::DeleteMethod::NsFileManager);
    t.delete(f).is_ok()
}
