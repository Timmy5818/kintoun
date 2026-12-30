//! 哪些對話正在跑（側欄右邊轉圈圈用）。
//! 兩個來源：Kumohane AI 自己的聊天視窗（每個視窗寫一個小檔案），和終端機裡的 AI 工具（Claude Code 自己會記狀態；agy、Copilot 見 tools.rs）。

use super::tools::Live;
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

/// Claude Code 記在 `~/.claude/sessions/<行程>.json` 的狀態：
/// （行程, 對話, 正在回答, 是使用者自己在命令列或編輯器打開的）。看不懂就當作沒有
fn claude_session(json: &str) -> Option<(u32, String, bool, bool)> {
    let v: Value = serde_json::from_str(json).ok()?;
    let pid = u32::try_from(v["pid"].as_u64()?).ok()?;
    let by_program = v["entrypoint"].as_str().is_none_or(|e| e.starts_with("sdk")); // 我們啟動的是 sdk-cli
    Some((pid, format!("local-claude/{}", v["sessionId"].as_str()?), v["status"] == "busy", !by_program))
}

/// （全部正在跑的對話, 也開在命令列的 Claude Code 對話, 開著的 Copilot 和 agy 對話）；`projects` 是 Claude Code 放對話的資料夾
pub(super) fn all(projects: Option<&Path>) -> (BTreeSet<String>, BTreeSet<String>, Vec<Live>) {
    let files = |d: PathBuf| fs::read_dir(d).into_iter().flatten().flatten().map(|f| f.path());
    let (mut out, mut open) = (BTreeSet::new(), BTreeSet::new());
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
            && let Some((pid, key, busy, by_user)) = fs::read_to_string(&f).ok().and_then(|s| claude_session(&s))
            && (busy || by_user)
            && alive(pid)
        {
            if by_user {
                open.insert(key.clone());
            }
            if busy {
                out.insert(key);
            }
        }
    }
    let live = super::tools::live();
    out.extend(live.iter().filter(|l| l.busy).map(|l| l.key.clone()));
    (out, open, live)
}

/// Copilot、agy 的記號分不出是命令列還是我們自己開的：`held` 是我們正開著的那段，
/// 要有第二個程式也開著才算，不然照我們打開之前看到的（`was`）
pub(super) fn elsewhere(l: &Live, held: Option<&str>, was: &BTreeSet<String>) -> bool {
    held != Some(l.key.as_str()) || l.by > 1 || was.contains(&l.key)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_claude_sessions() {
        let j = |s: &str, e: &str| format!(r#"{{"pid":7,"sessionId":"a-b","status":"{s}","entrypoint":"{e}"}}"#);
        let id = || "local-claude/a-b".to_owned();
        assert_eq!(claude_session(&j("busy", "cli")), Some((7, id(), true, true)));
        assert_eq!(claude_session(&j("idle", "cli")), Some((7, id(), false, true)));
        assert_eq!(claude_session(&j("busy", "sdk-cli")), Some((7, id(), true, false))); // 我們自己啟動的
        assert_eq!(claude_session(r#"{"pid":7,"sessionId":"a"}"#), Some((7, "local-claude/a".into(), false, false)));
        assert_eq!(claude_session("壞掉的檔案"), None);
    }

    #[test]
    fn our_own_run_is_not_the_command_line() {
        let l = |by| Live { key: "local-agy/a".into(), by, busy: true };
        let (none, was) = (BTreeSet::new(), BTreeSet::from(["local-agy/a".to_owned()]));
        assert!(elsewhere(&l(1), None, &none)); // 我們沒開，那就是別人開的
        assert!(!elsewhere(&l(1), Some("local-agy/a"), &none));
        assert!(elsewhere(&l(1), Some("local-agy/a"), &was)); // 我們打開之前就在了
        assert!(elsewhere(&l(2), Some("local-agy/a"), &none));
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
