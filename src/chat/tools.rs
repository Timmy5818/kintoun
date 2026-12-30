//! Antigravity（agy）和 GitHub Copilot 自己存在電腦裡的對話檔：改名、刪除、看哪些正在回答。
//! ACP 沒有這些功能，只好直接看它們的檔案；格式改了、看不懂時一律當作沒有。

use super::store;
use crate::{hooks::Tool, platform::alive};
use std::{
    fs,
    io::{Read, Seek, SeekFrom},
    path::{Path, PathBuf},
    thread,
    time::Duration,
};

fn kind(cmd: &str) -> Option<Tool> {
    let prog = cmd.split_whitespace().next()?;
    match Path::new(prog).file_stem()?.to_str()? {
        "agy" => Some(Tool::Antigravity),
        "copilot" => Some(Tool::Copilot),
        _ => None,
    }
}

/// 工具放對話的資料夾
fn root(tool: Tool, home: &Path) -> PathBuf {
    tool.home(home).join(if tool == Tool::Copilot { "session-state" } else { "antigravity-cli" })
}

fn entries(d: &Path) -> impl Iterator<Item = fs::DirEntry> + use<> {
    fs::read_dir(d).into_iter().flatten().flatten()
}

/// 寫到暫存檔再換過去，寫到一半斷掉也不會弄壞原本的
fn replace(f: &Path, text: &str) -> bool {
    let tmp = f.with_extension("kintoun-tmp");
    fs::write(&tmp, text).and_then(|()| fs::rename(&tmp, f)).is_ok()
}

// ───────────── 刪除 ─────────────

/// 這段對話在工具那邊的檔案，主要的檔案在最前面；不認得的工具是空的
fn files(cmd: &str, id: &str, home: &Path) -> Vec<PathBuf> {
    let Some(tool) = kind(cmd).filter(|_| store::ok(id)) else { return vec![] };
    let root = root(tool, home);
    if tool == Tool::Copilot {
        return Some(root.join(id)).filter(|d| d.is_dir()).into_iter().collect();
    }
    // <編號>.db（舊的是 .pb），可能還有 .db-wal、.db-shm
    let mut v: Vec<PathBuf> = entries(&root.join("conversations"))
        .filter(|e| e.file_name().to_string_lossy().strip_prefix(id).is_some_and(|r| r.starts_with('.')))
        .map(|e| e.path())
        .collect();
    v.sort();
    if !v.is_empty() {
        v.extend([root.join("brain").join(id), note(&root, id)].into_iter().filter(|p| p.exists()));
    }
    v
}

/// 移到垃圾桶（檔案移走後工具的清單就不會再有它）。
/// None＝不認得這個工具，或找不到檔案；Some(false)＝移不走（多半是別的地方正開著）
pub fn remove(cmd: &str, id: &str) -> Option<bool> {
    let v = files(cmd, id, &dirs::home_dir()?);
    let main = v.first()?;
    // 剛關掉的程式可能還要一下子才放開檔案
    let ok = (0..10).any(|i| {
        if i > 0 {
            thread::sleep(Duration::from_millis(200));
        }
        store::to_bin(main)
    });
    if ok {
        for f in v.iter().skip(1).filter(|f| f.exists()) {
            store::to_bin(f);
        }
    }
    Some(ok)
}

// ───────────── 名稱 ─────────────

/// agy 記名稱的小檔案，內容像 `title:"名稱" marked_as_unread:false`
fn note(root: &Path, id: &str) -> PathBuf {
    root.join("annotations").join(format!("{id}.pbtxt"))
}

/// `title:"…"` 引號裡面的範圍
fn title_span(s: &str) -> Option<std::ops::Range<usize>> {
    let at = s.match_indices("title:").find(|(i, _)| *i == 0 || s.as_bytes()[i - 1].is_ascii_whitespace())?.0 + 6;
    let start = at + s[at..].find('"').filter(|n| s[at..at + n].trim().is_empty())? + 1;
    let mut skip = false;
    for (i, c) in s[start..].char_indices() {
        match c {
            _ if skip => skip = false,
            '\\' => skip = true,
            '"' => return Some(start..start + i),
            _ => {}
        }
    }
    None
}

fn unescape(s: &str) -> String {
    let (b, mut out, mut i) = (s.as_bytes(), vec![], 0);
    while i < b.len() {
        if b[i] != b'\\' || i + 1 == b.len() {
            out.push(b[i]);
            i += 1;
            continue;
        }
        let oct = b[i + 1..].iter().take(3).take_while(|c| (b'0'..=b'7').contains(c)).count();
        if oct > 0 {
            out.push(b[i + 1..=i + oct].iter().fold(0u32, |n, c| n * 8 + u32::from(c - b'0')) as u8);
            i += 1 + oct;
        } else {
            out.push(match b[i + 1] {
                b'n' | b'r' | b't' => b' ',
                c => c,
            });
            i += 2;
        }
    }
    String::from_utf8_lossy(&out).into_owned()
}

fn set_note(s: &str, title: &str) -> String {
    let t = title.replace('\\', r"\\").replace('"', "\\\"");
    match title_span(s) {
        Some(r) => format!("{}{t}{}", &s[..r.start], &s[r.end..]),
        None => format!("title:\"{t}\" {s}").trim_end().to_owned(),
    }
}

/// Copilot 的 workspace.yaml 裡 `name:` 那一行；太長被折成好幾行的不處理
fn yaml_name(s: &str) -> Option<String> {
    let mut l = s.lines();
    let v = l.find_map(|x| x.strip_prefix("name:"))?.trim();
    if v.is_empty() || v.starts_with(['|', '>']) || l.next().is_some_and(|n| n.starts_with(' ')) {
        return None;
    }
    if v.starts_with('"') {
        return serde_json::from_str(v).ok();
    }
    Some(v.strip_prefix('\'').and_then(|v| v.strip_suffix('\'')).map_or_else(|| v.to_owned(), |v| v.replace("''", "'")))
}

fn set_yaml_name(s: &str, title: &str) -> String {
    let name = format!("name: {}", serde_json::json!(title));
    let (mut out, mut done, mut skip) = (vec![], false, false);
    for l in s.lines() {
        if skip && (l.is_empty() || l.starts_with([' ', '\t'])) {
            continue;
        }
        skip = l.starts_with("name:");
        if skip {
            out.push(name.clone());
            done = true;
        } else if !l.starts_with("user_named:") {
            out.push(l.to_owned());
        }
    }
    if !done {
        out.push(name);
    }
    out.push("user_named: true\n".into());
    out.join("\n")
}

/// 工具現在記的名稱（在工具裡改了名，這裡馬上看得到）
pub fn name(cmd: &str, id: &str) -> Option<String> {
    name_in(cmd, id, &dirs::home_dir()?)
}

fn name_in(cmd: &str, id: &str, home: &Path) -> Option<String> {
    let tool = kind(cmd).filter(|_| store::ok(id))?;
    let root = root(tool, home);
    let t = if tool == Tool::Copilot {
        yaml_name(&fs::read_to_string(root.join(id).join("workspace.yaml")).ok()?)?
    } else {
        let s = fs::read_to_string(note(&root, id)).ok()?;
        unescape(&s[title_span(&s)?])
    };
    Some(t.split_whitespace().collect::<Vec<_>>().join(" ")).filter(|t| !t.is_empty())
}

/// 把工具那邊的名稱也改掉
pub fn rename(cmd: &str, id: &str, title: &str) -> bool {
    dirs::home_dir().is_some_and(|h| rename_in(cmd, id, title, &h))
}

fn rename_in(cmd: &str, id: &str, title: &str, home: &Path) -> bool {
    let Some(tool) = kind(cmd).filter(|_| !files(cmd, id, home).is_empty()) else { return false };
    let root = root(tool, home);
    if tool == Tool::Copilot {
        let f = root.join(id).join("workspace.yaml");
        return fs::read_to_string(&f).is_ok_and(|s| replace(&f, &set_yaml_name(&s, title)));
    }
    let f = note(&root, id);
    let _ = fs::create_dir_all(root.join("annotations"));
    replace(&f, &set_note(&fs::read_to_string(&f).unwrap_or_default(), title))
}

// ───────────── 開著、正在回答 ─────────────

/// 開著的對話（分不出是命令列還是我們自己開的）
#[derive(Debug, PartialEq)]
pub struct Live {
    /// 來源/編號
    pub key: String,
    /// 幾個程式開著它
    pub by: usize,
    /// 正在回答
    pub busy: bool,
}

pub fn live() -> Vec<Live> {
    let Some(home) = dirs::home_dir() else { return vec![] };
    let mut v = copilot_live(&root(Tool::Copilot, &home));
    v.extend(agy_live(&root(Tool::Antigravity, &home)));
    v
}

/// Copilot：開著的對話有 `inuse.<行程>.lock`，events.jsonl 記每一輪的開始和結束
fn copilot_live(root: &Path) -> Vec<Live> {
    entries(root)
        .filter_map(|d| {
            let by = entries(&d.path())
                .filter(|f| {
                    let n = f.file_name();
                    let pid = n.to_str().and_then(|n| n.strip_prefix("inuse.")?.strip_suffix(".lock")?.parse().ok());
                    pid.is_some_and(alive)
                })
                .count();
            (by > 0).then_some(())?;
            let busy = tail(&d.path().join("events.jsonl"), 256 << 10).is_some_and(|(s, whole)| in_turn(&s).unwrap_or(!whole));
            Some(Live { key: format!("local-copilot/{}", d.file_name().to_str()?), by, busy })
        })
        .collect()
}

/// 最後一個記號是「開始」還是「結束」；都沒有就是 None
fn in_turn(events: &str) -> Option<bool> {
    events.lines().rev().find_map(|l| {
        let kind = l.strip_prefix("{\"type\":\"")?.split('"').next()?;
        match kind {
            "user.message" | "assistant.turn_start" => Some(true),
            "assistant.turn_end" | "abort" | "session.error" | "session.shutdown" | "session.resume" | "session.start" => Some(false),
            _ => None,
        }
    })
}

/// 檔案最後一段，和是不是整個檔案都在裡面了
pub(super) fn tail(f: &Path, max: u64) -> Option<(String, bool)> {
    let mut f = fs::File::open(f).ok()?;
    let len = f.metadata().ok()?.len();
    f.seek(SeekFrom::Start(len.saturating_sub(max))).ok()?;
    let mut b = vec![];
    f.read_to_end(&mut b).ok()?;
    Some((String::from_utf8_lossy(&b).into_owned(), len <= max))
}

/// agy：開著的對話會鎖住 `presence/<編號>.lock`；有沒有在回答看總表（被強制關掉的會一直停在「執行中」，所以不能只看總表）
fn agy_live(root: &Path) -> Vec<Live> {
    let open: Vec<String> = entries(&root.join("presence"))
        .filter(|f| {
            fs::OpenOptions::new()
                .read(true)
                .write(true)
                .open(f.path())
                .is_ok_and(|f| matches!(f.try_lock(), Err(fs::TryLockError::WouldBlock)))
        })
        .filter_map(|f| Some(f.file_name().to_str()?.strip_suffix(".lock")?.to_owned()))
        .filter(|id| store::ok(id))
        .collect();
    if open.is_empty() {
        return vec![]; // 沒有開著的就不用去查總表
    }
    let busy = sqlite::column(
        &root.join("conversation_summaries.db"),
        c"SELECT conversation_id FROM conversation_summaries WHERE status='CASCADE_RUN_STATUS_RUNNING'",
    );
    open.into_iter().map(|id| Live { busy: busy.contains(&id), key: format!("local-agy/{id}"), by: 1 }).collect()
}

/// 只讀一欄文字。用系統內建的 SQLite（Windows 的 winsqlite3.dll、macOS 的 libsqlite3），不用多帶一份
mod sqlite {
    use std::{
        ffi::{CStr, CString, c_char, c_int, c_void},
        path::Path,
        ptr::{null, null_mut},
    };

    #[cfg_attr(windows, link(name = "winsqlite3", kind = "raw-dylib"))]
    #[cfg_attr(not(windows), link(name = "sqlite3"))]
    unsafe extern "system" {
        fn sqlite3_open_v2(file: *const c_char, db: *mut *mut c_void, flags: c_int, vfs: *const c_char) -> c_int;
        fn sqlite3_busy_timeout(db: *mut c_void, ms: c_int) -> c_int;
        fn sqlite3_prepare_v2(db: *mut c_void, sql: *const c_char, len: c_int, st: *mut *mut c_void, rest: *mut *const c_char) -> c_int;
        fn sqlite3_step(st: *mut c_void) -> c_int;
        fn sqlite3_column_text(st: *mut c_void, i: c_int) -> *const c_char;
        fn sqlite3_finalize(st: *mut c_void) -> c_int;
        fn sqlite3_close(db: *mut c_void) -> c_int;
    }

    pub fn column(file: &Path, sql: &CStr) -> Vec<String> {
        const READONLY: c_int = 1;
        const ROW: c_int = 100;
        let Some(f) = file.to_str().and_then(|f| CString::new(f).ok()) else { return vec![] };
        let (mut db, mut st, mut out) = (null_mut(), null_mut(), vec![]);
        // SAFETY: 照 SQLite 的規定：打開失敗也要關；文字在下一次 step 之前有效，馬上複製出來
        unsafe {
            if sqlite3_open_v2(f.as_ptr(), &mut db, READONLY, null()) == 0 {
                sqlite3_busy_timeout(db, 100);
                if sqlite3_prepare_v2(db, sql.as_ptr(), -1, &mut st, null_mut()) == 0 {
                    while sqlite3_step(st) == ROW {
                        let t = sqlite3_column_text(st, 0);
                        if !t.is_null() {
                            out.push(CStr::from_ptr(t).to_string_lossy().into_owned());
                        }
                    }
                }
                sqlite3_finalize(st);
            }
            sqlite3_close(db);
        }
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn temp(name: &str) -> PathBuf {
        let h = std::env::temp_dir().join(format!("kintoun-tools-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&h);
        h
    }

    #[test]
    fn finds_the_tools_own_files() {
        let h = temp("files");
        let g = h.join(".gemini/antigravity-cli");
        for d in ["conversations", "brain/a-1", "brain/a-12", "annotations"] {
            fs::create_dir_all(g.join(d)).unwrap();
        }
        for f in ["conversations/a-1.db", "conversations/a-1.db-wal", "conversations/a-12.db", "conversations/b.pb", "annotations/a-1.pbtxt"] {
            fs::write(g.join(f), "").unwrap();
        }
        let names = |cmd: &str, id: &str| -> Vec<String> {
            files(cmd, id, &h).iter().map(|p| p.strip_prefix(&g).unwrap().to_string_lossy().replace('\\', "/")).collect()
        };
        // 不能碰到編號開頭一樣的 a-12
        assert_eq!(names("agy acp", "a-1"), ["conversations/a-1.db", "conversations/a-1.db-wal", "brain/a-1", "annotations/a-1.pbtxt"]);
        assert_eq!(names("agy acp", "b"), ["conversations/b.pb"]);
        for (cmd, id) in [("agy acp", "no"), ("agy acp", ""), ("agy acp", "../a-1"), ("other acp", "a-1"), ("copilot --acp", "a-1")] {
            assert!(files(cmd, id, &h).is_empty(), "{cmd} {id}");
        }
        // 改名：沒有小檔案就新增；沒有這段對話就不要亂建
        let t = r#"山的"故事"\A"#;
        assert!(rename_in("agy acp", "b", t, &h));
        assert_eq!(name_in("agy acp", "b", &h).as_deref(), Some(t));
        assert!(!rename_in("agy acp", "no", t, &h));
        assert!(!rename_in("other", "b", t, &h));
        fs::remove_dir_all(&h).unwrap();
    }

    #[test]
    fn agy_name_keeps_the_rest() {
        let s = "title:\"舊\\\"的\" last_user_view_time:{seconds:1 nanos:2} marked_as_unread:false";
        assert_eq!(unescape(&s[title_span(s).unwrap()]), "舊\"的");
        assert_eq!(set_note(s, "新\"的"), "title:\"新\\\"的\" last_user_view_time:{seconds:1 nanos:2} marked_as_unread:false");
        assert_eq!(set_note("marked_as_unread:true", "a"), "title:\"a\" marked_as_unread:true");
        assert_eq!(set_note("", "a"), "title:\"a\"");
        assert_eq!(unescape(r"\345\261\261\n1"), "山 1");
        assert_eq!(title_span("subtitle:\"x\""), None);
        assert_eq!(title_span("title:\"沒關"), None);
    }

    #[test]
    fn copilot_name() {
        let s = "id: x\nname: 'It''s: OK'\nuser_named: false\nsummary_count: 0\n";
        assert_eq!(yaml_name(s).as_deref(), Some("It's: OK"));
        let n = set_yaml_name(s, "a: \"b\" # c");
        assert_eq!(n, "id: x\nname: \"a: \\\"b\\\" # c\"\nsummary_count: 0\nuser_named: true\n");
        assert_eq!(yaml_name(&n).as_deref(), Some("a: \"b\" # c"));
        let long = "name: >-\n  一\n  二\nuser_named: false\n";
        assert_eq!(yaml_name(long), None);
        assert_eq!(set_yaml_name(long, "三"), "name: \"三\"\nuser_named: true\n");
        assert_eq!(yaml_name("client_name: x\nname: 山\n").as_deref(), Some("山"));
    }

    #[test]
    fn agy_open_means_locked() {
        let h = temp("agy-open");
        fs::create_dir_all(h.join("presence")).unwrap();
        let on = fs::File::create(h.join("presence/on-1.lock")).unwrap();
        on.lock().unwrap();
        fs::write(h.join("presence/off-1.lock"), "").unwrap();
        assert_eq!(agy_live(&h), [Live { key: "local-agy/on-1".into(), by: 1, busy: false }]);
        drop(on);
        assert_eq!(agy_live(&h), []);
        let _ = fs::remove_dir_all(&h);
    }

    #[test]
    fn copilot_turns() {
        let e = |v: &[&str]| v.iter().map(|t| format!("{{\"type\":\"{t}\",\"data\":{{}}}}\n")).collect::<String>();
        assert_eq!(in_turn(&e(&["user.message", "assistant.turn_start", "instruction.update"])), Some(true));
        assert_eq!(in_turn(&e(&["assistant.turn_start", "assistant.turn_end", "session.usage_checkpoint"])), Some(false));
        assert_eq!(in_turn("半行\"}\n"), None);
        // 沒有行程的鎖（當掉留下的）不算
        let h = temp("busy");
        for (id, pid) in [("on", std::process::id()), ("dead", u32::MAX)] {
            fs::create_dir_all(h.join(id)).unwrap();
            fs::write(h.join(id).join(format!("inuse.{pid}.lock")), "").unwrap();
            fs::write(h.join(id).join("events.jsonl"), e(&["user.message"])).unwrap();
        }
        assert_eq!(copilot_live(&h), [Live { key: "local-copilot/on".into(), by: 1, busy: true }]);
        fs::remove_dir_all(&h).unwrap();
    }

    #[test]
    fn reads_with_the_system_sqlite() {
        assert_eq!(sqlite::column(Path::new(":memory:"), c"SELECT '山' UNION ALL SELECT 'b'"), ["山", "b"]);
        assert!(sqlite::column(Path::new("/沒有/這個.db"), c"SELECT 1").is_empty());
    }
}
