//! 我們自己存的對話紀錄：給沒有可讀紀錄檔的來源用（agy、Copilot 走 ACP，自訂 AI 網址）。
//! 一個對話一個 JSON 檔，放在設定資料夾的 `chats/<來源>/<編號>.json`。

use super::history::Item;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::{
    collections::HashMap,
    fs,
    path::{Path, PathBuf},
    sync::Mutex,
    time::SystemTime,
};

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

pub fn save(source: &str, id: &str, log: &Log) -> bool {
    let (Some(f), Ok(b)) = (file(source, id), serde_json::to_vec(log)) else { return false };
    write(&f, &b)
}

/// 上次存檔失敗的原因；聊天視窗會拿走並顯示出來
static FAILED: Mutex<Option<String>> = Mutex::new(None);

pub fn take_error() -> Option<String> {
    FAILED.lock().ok()?.take()
}

/// 先寫到暫存檔再換過去，中途斷掉也不會弄壞原本的檔案。
/// 暫存檔每個程式各用各的：聊天視窗、快速提問、設定視窗可能同時在存
pub fn write(f: &Path, b: &[u8]) -> bool {
    let tmp = f.with_extension(format!("{}.tmp", std::process::id()));
    let r = f
        .parent()
        .map_or(Ok(()), fs::create_dir_all)
        .and_then(|()| fs::write(&tmp, b))
        .and_then(|()| fs::rename(&tmp, f));
    if let Err(e) = &r {
        let _ = fs::remove_file(&tmp);
        if let Ok(mut x) = FAILED.lock() {
            *x = Some(format!("存不進去：{e}"));
        }
    }
    r.is_ok()
}

/// 別的視窗也在用同一段對話：`disk` 比我們上次存的（前 `saved` 則）多出來的，接在我們新的訊息前面。
/// None = 沒有多出來的
pub fn merge(disk: &[Value], ours: &[Value], saved: usize) -> Option<Vec<Value>> {
    (disk.len() > saved).then(|| [disk, ours.get(saved..).unwrap_or_default()].concat())
}

pub fn remove(source: &str, id: &str) -> bool {
    file(source, id).is_some_and(|f| to_bin(&f))
}

static SEEN: Mutex<Option<HashMap<PathBuf, (SystemTime, Item)>>> = Mutex::new(None);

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
            // 側欄每幾秒會問一次；對話裡可能有圖片，沒改過的檔案不要重讀
            let at = e.metadata().ok()?.modified().ok()?;
            let mut seen = SEEN.lock().ok()?;
            let seen = seen.get_or_insert_default();
            if let Some((_, i)) = seen.get(&p).filter(|(t, _)| *t == at) {
                return Some(i.clone());
            }
            let log: Log = serde_json::from_slice(&fs::read(&p).ok()?).ok()?;
            let i = Item {
                id,
                title: log.title,
                cwd: log.cwd,
                time: log.time,
            };
            seen.insert(p, (at, i.clone()));
            Some(i)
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

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn two_windows_keep_both_messages() {
        let (a, b, c) = (json!("a"), json!("b"), json!("c"));
        // 存過 1 則；別的視窗加了 b，我們加了 c
        assert_eq!(merge(&[a.clone(), b.clone()], &[a.clone(), c.clone()], 1), Some(vec![a.clone(), b, c.clone()]));
        assert_eq!(merge(std::slice::from_ref(&a), &[a.clone(), c], 1), None);
    }

    #[test]
    fn a_failed_save_is_reported() {
        let d = std::env::temp_dir().join(format!("kintoun-store-{}", std::process::id()));
        fs::create_dir_all(d.join("x")).unwrap();
        assert!(write(&d.join("a.json"), b"1") && fs::read(d.join("a.json")).unwrap() == b"1");
        assert!(!write(&d.join("x"), b"1")); // 是資料夾，換不過去
        assert!(take_error().is_some());
        assert_eq!(fs::read_dir(&d).unwrap().count(), 2); // 暫存檔有收掉
        let _ = fs::remove_dir_all(d);
    }
}
