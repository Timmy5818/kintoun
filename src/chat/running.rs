//! 哪些對話正在跑（側欄右邊轉圈圈用）。
//! 兩個來源：Kumohane AI 自己的聊天視窗（每個視窗寫一個小檔案），和終端機裡的 AI 工具（Claude Code 自己會記狀態；agy、Copilot 見 tools.rs）。

use crate::platform::alive;
use serde_json::Value;
use std::{collections::BTreeSet, fs, path::{Path, PathBuf}};

fn dir() -> PathBuf {
    crate::config::dir().join("running")
}

/// 這個視窗正在跑哪段對話（來源/編號）；None = 沒在跑
pub(super) fn mark(key: Option<&str>) {
    let file = dir().join(std::process::id().to_string());
    let _ = match key {
        Some(k) => fs::create_dir_all(dir()).and_then(|()| fs::write(file, k)),
        None => fs::remove_file(file),
    };
}

/// Claude Code 記在 `~/.claude/sessions/<行程>.json` 的狀態：正在回答的才算。看不懂就當作沒在跑
fn busy_claude(json: &str) -> Option<(u32, String)> {
    let v: Value = serde_json::from_str(json).ok()?;
    let pid = u32::try_from(v["pid"].as_u64()?).ok()?;
    (v["status"] == "busy").then(|| Some((pid, format!("local-claude/{}", v["sessionId"].as_str()?))))?
}

/// 全部正在跑的對話；`projects` 是 Claude Code 放對話的資料夾
pub(super) fn all(projects: Option<&Path>) -> BTreeSet<String> {
    let files = |d: PathBuf| fs::read_dir(d).into_iter().flatten().flatten().map(|f| f.path());
    let mut out = BTreeSet::new();
    for f in files(dir()) {
        let Some(pid) = f.file_name().and_then(|n| n.to_str()?.parse().ok()) else { continue };
        if alive(pid) {
            out.extend(fs::read_to_string(&f).ok());
        } else {
            let _ = fs::remove_file(f); // 視窗沒有正常結束留下來的
        }
    }
    for f in projects.and_then(Path::parent).into_iter().flat_map(|p| files(p.join("sessions"))) {
        if f.extension().is_some_and(|e| e == "json")
            && let Some((pid, key)) = fs::read_to_string(&f).ok().and_then(|s| busy_claude(&s))
            && alive(pid)
        {
            out.insert(key);
        }
    }
    out.extend(super::tools::running());
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_busy_sessions_count() {
        let j = |s: &str| format!(r#"{{"pid":7,"sessionId":"a-b","status":"{s}"}}"#);
        assert_eq!(busy_claude(&j("busy")), Some((7, "local-claude/a-b".into())));
        assert_eq!(busy_claude(&j("idle")), None);
        assert_eq!(busy_claude(r#"{"pid":7,"sessionId":"a"}"#), None);
        assert_eq!(busy_claude("壞掉的檔案"), None);
    }

    #[test]
    fn knows_which_process_is_alive() {
        assert!(alive(std::process::id()));
        let mut c = std::process::Command::new(std::env::current_exe().unwrap())
            .arg("--list").stdout(std::process::Stdio::null()).spawn().unwrap();
        let _ = c.wait();
        assert!(!alive(c.id())); // 結束了就算還握著它也不算活著
    }
}
