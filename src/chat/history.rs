//! 舊對話：讀 Claude Code 存在 `~/.claude/projects/<資料夾>/<編號>.jsonl` 的紀錄。
//! 官方說這個格式會變，所以只拿最基本的欄位，看不懂的行一律略過，不會因此出錯。

use super::claude::result_text;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    fs,
    io::{BufRead, BufReader, Write},
    path::{Path, PathBuf},
    time::UNIX_EPOCH,
};

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
pub struct Item {
    pub id: String,
    pub title: String,
    pub cwd: String,
    /// 最後修改時間（毫秒）
    pub time: i64,
}

pub fn root() -> Option<PathBuf> {
    let base = std::env::var_os("CLAUDE_CONFIG_DIR")
        .map(PathBuf::from)
        .or_else(|| dirs::home_dir().map(|h| h.join(".claude")))?;
    Some(base.join("projects"))
}

/// 使用者真正打的字（系統自動加的 `<...>` 標記、工具結果都不算）
fn user_text(v: &Value) -> Option<String> {
    if v["type"] != "user" || v["isSidechain"] == true || v["isMeta"] == true {
        return None;
    }
    let c = &v["message"]["content"];
    let t = match c {
        Value::String(s) => s.clone(),
        Value::Array(a) => a
            .iter()
            .filter(|b| b["type"] == "text")
            .filter_map(|b| b["text"].as_str())
            .collect::<Vec<_>>()
            .join("\n"),
        _ => return None,
    };
    let t = t.trim();
    (!t.is_empty() && !t.starts_with('<')).then(|| t.to_owned())
}

/// 一個檔案的標題、資料夾。只讀前面一段，大檔案也很快。
pub fn summarize(file: &Path) -> Option<Item> {
    let id = file.file_stem()?.to_str()?.to_owned();
    let time = fs::metadata(file)
        .and_then(|m| m.modified())
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map_or(0, |d| d.as_millis() as i64);
    let lines = BufReader::new(fs::File::open(file).ok()?)
        .lines()
        .map_while(Result::ok)
        .take(400);
    let mut it = summarize_lines(id, time, lines)?;
    // 聊到一半才改的名字在後面；Claude Code 會一直補在檔案尾巴，看最後一段就夠
    if let Some(t) = super::tools::tail(file, 2 << 20).and_then(|(s, _)| last_name(&s)) {
        it.title = clean(&t);
    }
    Some(it)
}

fn clean(title: &str) -> String {
    let t = strip_paste(title).split_whitespace().collect::<Vec<_>>().join(" ");
    t.chars().take(120).collect()
}

fn last_name(s: &str) -> Option<String> {
    s.lines().rev().filter(|l| l.contains("\"custom-title\"")).find_map(|l| {
        let v: Value = serde_json::from_str(l).ok()?;
        (v["type"] == "custom-title").then(|| v["customTitle"].as_str().map(str::to_owned))?
    })
}

/// 改名：跟在 Claude Code 裡打 /rename 一樣，在檔案後面補一行。Claude Code 開著也沒關係，它會認比較新的
pub fn name_line(id: &str, title: &str) -> String {
    // 欄位順序跟 Claude Code 寫的一樣
    format!(r#"{{"type":"custom-title","customTitle":{},"sessionId":{}}}"#, json!(title), json!(id))
}

pub fn rename(file: &Path, title: &str) -> bool {
    let Some(id) = file.file_stem().and_then(|s| s.to_str()) else { return false };
    let line = name_line(id, title);
    // 上一行萬一沒有換行，不要黏在一起
    let gap = if super::tools::tail(file, 1).is_some_and(|(s, _)| s == "\n") { "" } else { "\n" };
    fs::OpenOptions::new().append(true).open(file).and_then(|mut f| f.write_all(format!("{gap}{line}\n").as_bytes())).is_ok()
}

/// 同上，但內容是現成的幾行（遠端用 SSH 讀回來的）
pub fn summarize_lines(id: String, time: i64, lines: impl Iterator<Item = String>) -> Option<Item> {
    let mut cwd = String::new();
    let mut title = None;
    let mut custom = None;
    for line in lines {
        let Ok(v) = serde_json::from_str::<Value>(&line) else {
            continue;
        };
        if v["type"] == "custom-title" {
            custom = v["customTitle"].as_str().map(str::to_owned);
        }
        if cwd.is_empty()
            && let Some(c) = v["cwd"].as_str()
        {
            cwd = c.to_owned();
        }
        if title.is_none() {
            title = user_text(&v);
        }
    }
    let title = clean(&custom.or(title)?);
    Some(Item {
        id,
        title,
        cwd,
        time,
    })
}

/// 全部對話，新的在前（最多 300 段）。
/// 先照檔案修改時間排，只讀最新的那些；讀過、沒改過的檔案用上次的結果（對話很多時才不會每次都卡住）
pub fn list(root: &Path) -> Vec<Item> {
    use std::collections::HashMap;
    use std::sync::Mutex;
    use std::time::SystemTime;
    type Seen = HashMap<PathBuf, (SystemTime, Option<Item>)>;
    static CACHE: Mutex<Option<Seen>> = Mutex::new(None);
    let mut files: Vec<(PathBuf, SystemTime)> = fs::read_dir(root)
        .into_iter()
        .flatten()
        .flatten()
        .filter(|d| d.path().is_dir())
        .flat_map(|d| fs::read_dir(d.path()).into_iter().flatten().flatten())
        .map(|f| f.path())
        .filter(|p| p.extension().is_some_and(|e| e == "jsonl"))
        .filter_map(|p| {
            let t = fs::metadata(&p).and_then(|m| m.modified()).ok()?;
            Some((p, t))
        })
        .collect();
    files.sort_by_key(|f| std::cmp::Reverse(f.1));
    let mut guard = CACHE.lock().unwrap_or_else(|e| e.into_inner());
    let cache = guard.get_or_insert_with(HashMap::new);
    let mut v = vec![];
    for (p, t) in files {
        if v.len() >= 300 {
            break;
        }
        let item = match cache.get(&p) {
            Some((seen, it)) if *seen == t => it.clone(),
            _ => {
                let it = summarize(&p);
                cache.insert(p.clone(), (t, it.clone()));
                it
            }
        };
        if let Some(i) = item {
            v.push(i);
        }
    }
    v.sort_by_key(|i| std::cmp::Reverse(i.time));
    v
}

pub fn find(root: &Path, id: &str) -> Option<PathBuf> {
    if id.is_empty() || !id.chars().all(|c| c.is_ascii_alphanumeric() || c == '-') {
        return None; // 防止用編號跳出資料夾
    }
    fs::read_dir(root)
        .ok()?
        .flatten()
        .map(|d| d.path().join(format!("{id}.jsonl")))
        .find(|p| p.is_file())
}

/// 整段對話，轉成畫面用的格式：
/// `[{role:"user", parts:[{type:"text"}]}, {role:"assistant", parts:[{type:"text"}|{type:"tool", id, name, input, ok, output}]}]`
pub fn load(file: &Path) -> Vec<Value> {
    let Ok(f) = fs::File::open(file) else {
        return vec![];
    };
    load_lines(BufReader::new(f).lines().map_while(Result::ok))
}

/// 同上，但內容是現成的幾行
pub fn load_lines(lines: impl Iterator<Item = String>) -> Vec<Value> {
    let mut out: Vec<Value> = vec![];
    // 狀態列用：最後一次的上下文用量、模型、最後一輪花的時間
    let (mut used, mut model, mut asked, mut last) = (None::<u64>, String::new(), None::<i64>, None::<i64>);
    for line in lines {
        let Ok(v) = serde_json::from_str::<Value>(&line) else {
            continue;
        };
        if v["isSidechain"] == true {
            continue;
        }
        let ts = v["timestamp"].as_str().and_then(ms);
        if ts.is_some() {
            last = ts;
        }
        if let Some(n) = usage(&v["message"]) {
            used = Some(n);
        }
        if let Some(m) = v["message"]["model"].as_str().filter(|m| m.starts_with("claude")) {
            model = m.into();
        }
        if let Some(t) = user_text(&v) {
            // Claude Code 把長對話整理成摘要後，摘要是用「使用者訊息」的形式接在後面：不要畫成你說的話
            if v["isCompactSummary"] == true {
                out.push(json!({"role": "note", "parts": [{"type": "text", "text": t}]}));
                continue;
            }
            asked = ts.or(asked);
            out.push(json!({"role": "user", "parts": [{"type": "text", "text": t}]}));
            continue;
        }
        let Some(blocks) = v["message"]["content"].as_array() else {
            continue;
        };
        if v["type"] == "assistant" {
            if out.last().is_none_or(|m| m["role"] != "assistant") {
                out.push(json!({"role": "assistant", "parts": []}));
            }
            let parts = out.last_mut().and_then(|m| m["parts"].as_array_mut());
            let Some(parts) = parts else { continue };
            for b in blocks {
                match b["type"].as_str() {
                    Some("text") => {
                        let t = b["text"].as_str().unwrap_or("");
                        if !t.trim().is_empty() {
                            parts.push(json!({"type": "text", "text": t}));
                        }
                    }
                    Some("tool_use") => parts.push(json!({
                        "type": "tool", "id": b["id"], "name": b["name"], "input": b["input"],
                    })),
                    _ => {}
                }
            }
        } else if v["type"] == "user" {
            // 工具結果：放回對應的工具
            for b in blocks.iter().filter(|b| b["type"] == "tool_result") {
                let id = &b["tool_use_id"];
                if let Some(t) = out
                    .iter_mut()
                    .rev()
                    .filter_map(|m| m["parts"].as_array_mut())
                    .flatten()
                    .find(|p| p["type"] == "tool" && &p["id"] == id)
                {
                    t["ok"] = json!(b["is_error"] != true);
                    t["output"] = json!(result_text(&b["content"]));
                }
            }
        }
    }
    if let Some(m) = out.iter_mut().rev().find(|m| m["role"] == "assistant") {
        m["stat"] = json!({
            "used": used,
            "model": model,
            "turnMs": asked.zip(last).map(|(a, b)| (b - a).max(0)),
        });
    }
    out
}

/// 標題裡不要出現貼上的原文標籤：<pasted_content …>…</pasted_content …> 換成「〔貼上的內容〕」
pub fn strip_paste(t: &str) -> String {
    let mut out = String::new();
    let mut rest = t;
    while let Some(i) = rest.find("<pasted_content") {
        out.push_str(&rest[..i]);
        out.push_str("〔貼上的內容〕");
        rest = &rest[i..];
        match rest.find("</pasted_content") {
            Some(j) => {
                rest = &rest[j..];
                rest = rest.find('>').map_or("", |k| &rest[k + 1..]);
            }
            None => {
                rest = "";
            }
        }
    }
    out.push_str(rest);
    out.trim().to_owned()
}

/// 一則 AI 訊息用掉的上下文：輸入＋快取讀取＋快取寫入
pub fn usage(msg: &Value) -> Option<u64> {
    let u = msg.get("usage")?;
    let n = |k: &str| u[k].as_u64().unwrap_or(0);
    u.get("input_tokens")?;
    Some(n("input_tokens") + n("cache_read_input_tokens") + n("cache_creation_input_tokens"))
}

/// "2026-12-25T10:00:00.123Z" → 毫秒（只比較先後，用不到時區）
fn ms(t: &str) -> Option<i64> {
    let (d, rest) = t.split_once('T')?;
    let p: Vec<i64> = d.split('-').map(|x| x.parse().ok()).collect::<Option<_>>()?;
    let rest = rest.trim_end_matches('Z');
    let (hms, frac) = rest.split_once('.').unwrap_or((rest, "0"));
    let q: Vec<i64> = hms.split(':').map(|x| x.parse().ok()).collect::<Option<_>>()?;
    if p.len() != 3 || q.len() != 3 {
        return None;
    }
    let f: i64 = format!("{:0<3}", &frac[..frac.len().min(3)]).parse().ok()?;
    // 用簡單的日數換算，只要同一段對話內先後正確就好
    let days = p[0] * 372 + p[1] * 31 + p[2];
    Some(((days * 24 + q[0]) * 60 + q[1]) * 60_000 + q[2] * 1000 + f)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_late_rename_wins() {
        let f = std::env::temp_dir().join(format!("kintoun-name-{}.jsonl", std::process::id()));
        let line = |t: &str| format!(r#"{{"type":"custom-title","customTitle":"{t}","sessionId":"x"}}"#);
        let mut s = format!("{}\n{}\n", r#"{"type":"user","cwd":"/a","message":{"role":"user","content":"問題"}}"#, line("一"));
        s.push_str(&"{\"type\":\"x\"}\n".repeat(500)); // 超過開頭會讀的 400 行
        s.push_str(&line("二"));
        fs::write(&f, &s).unwrap();
        assert_eq!(summarize(&f).unwrap().title, "二");
        assert!(rename(&f, "三 \"引號\"")); // 最後一行沒有換行也要接得好
        assert!(rename(&f, "四"));
        assert_eq!(summarize(&f).unwrap().title, "四");
        let all = fs::read_to_string(&f).unwrap();
        assert!(all.lines().all(|l| serde_json::from_str::<Value>(l).is_ok()));
        assert!(all.contains(r#"{"type":"custom-title","customTitle":"四","sessionId":""#));
        fs::remove_file(&f).unwrap();
    }

    #[test]
    fn compact_summary_is_a_note() {
        let v = load_lines(
            [
                r#"{"type":"user","message":{"role":"user","content":"你好"}}"#,
                r#"{"type":"user","isCompactSummary":true,"message":{"role":"user","content":"This session is being continued..."}}"#,
            ]
            .into_iter()
            .map(String::from),
        );
        let roles: Vec<&str> = v.iter().filter_map(|m| m["role"].as_str()).collect();
        assert!(roles.starts_with(&["user", "note"]), "{roles:?}");
    }

    #[test]
    fn strips_pasted_blocks() {
        assert_eq!(strip_paste("看這個 <pasted_content id=\"a\">很長\n內容</pasted_content id=\"a\"> 謝謝"), "看這個 〔貼上的內容〕 謝謝");
        assert_eq!(strip_paste("<pasted_content id=x>沒結尾"), "〔貼上的內容〕");
        assert_eq!(strip_paste("普通"), "普通");
    }

    #[test]
    fn reads_saved_sessions() {
        let dir = std::env::temp_dir().join(format!("kintoun-hist-{}", std::process::id()));
        let proj = dir.join("-tmp-x");
        fs::create_dir_all(&proj).unwrap();
        let f = proj.join("abc-123.jsonl");
        fs::write(
            &f,
            [
                r#"{"type":"session-owner","sessionId":"abc-123"}"#,
                r#"not json"#,
                r#"{"type":"user","cwd":"/tmp/x","isMeta":true,"message":{"role":"user","content":"<local-command-caveat>x"}}"#,
                r#"{"type":"user","cwd":"/tmp/x","message":{"role":"user","content":[{"type":"text","text":"幫我\n  看一下"}]}}"#,
                r#"{"type":"assistant","message":{"content":[{"type":"thinking","thinking":""}]}}"#,
                r#"{"type":"assistant","message":{"content":[{"type":"text","text":"好"}]}}"#,
                r#"{"type":"assistant","message":{"content":[{"type":"tool_use","id":"t1","name":"Bash","input":{"command":"ls"}}]}}"#,
                r#"{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t1","content":"a.txt","is_error":false}]}}"#,
                r#"{"type":"assistant","isSidechain":true,"message":{"content":[{"type":"text","text":"子代理"}]}}"#,
                r#"{"type":"assistant","message":{"content":[{"type":"text","text":"完成"}]}}"#,
            ]
            .join("\n"),
        )
        .unwrap();
        let s = summarize(&f).unwrap();
        assert_eq!(
            (s.id.as_str(), s.title.as_str(), s.cwd.as_str()),
            ("abc-123", "幫我 看一下", "/tmp/x")
        );
        assert_eq!(list(&dir).len(), 1);
        assert_eq!(find(&dir, "abc-123"), Some(f.clone()));
        assert_eq!(find(&dir, "../x"), None);
        let m = load(&f);
        assert_eq!(m.len(), 2);
        assert_eq!(m[0]["parts"][0]["text"], "幫我\n  看一下");
        let parts = m[1]["parts"].as_array().unwrap();
        assert_eq!(parts.len(), 3);
        assert_eq!(parts[1]["output"], "a.txt");
        assert_eq!(parts[1]["ok"], true);
        assert_eq!(parts[2]["text"], "完成");
        fs::remove_dir_all(&dir).unwrap();
    }
}
