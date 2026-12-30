//! ACP（Agent Client Protocol）：Antigravity（`agy acp`）、GitHub Copilot（`copilot --acp --stdio`）
//! 都支援的通用協定。標準輸入／輸出上跑 JSON-RPC，一行一個。
//! 我們只當「畫面」：不提供讀寫檔案、終端機給 AI，AI 用它自己的工具；要做事前會來問權限。

use super::{claude::Ev, history::{Item, strip_paste}, store};
use serde_json::{Value, json};
use std::{
    collections::HashMap,
    io::{BufRead, BufReader, Write},
    process::{Child, ChildStdin, ChildStdout, Command, Stdio},
    sync::{Arc, Mutex, mpsc},
    thread,
    time::{Duration, Instant},
};

#[derive(Clone, Copy, PartialEq, Debug)]
enum Kind {
    Init,
    New,
    Load,
    Prompt,
}

#[derive(Default)]
struct State {
    next: u64,
    ids: HashMap<u64, Kind>,
    session: Option<String>,
    /// 還沒有 session 時先排隊的訊息
    queue: Vec<Value>,
    /// 正在 session/load：AI 會把舊內容重播一次，這段不當成新的回覆
    loading: bool,
    /// 對話是 AI 工具自己存的：重播的內容要收下來給畫面，接不上也不能偷偷開一段新的
    theirs: bool,
    replay: Vec<Value>,
    cwd: String,
    resume: Option<String>,
    /// 先前聊過的內容（接不上舊的 session 時才用）
    before: String,
}

/// 拿掉（None）就是關掉 AI 的輸入。Windows 上 npm 裝的工具外面包了一層 cmd，
/// 只結束那一層的話裡面的程式會留著；輸入關了它才會自己結束
type Input = Arc<Mutex<Option<ChildStdin>>>;

pub struct Acp {
    child: Child,
    w: Input,
    st: Arc<Mutex<State>>,
}

fn write(w: &Input, m: &Value) {
    if let Ok(mut w) = w.lock()
        && let Some(w) = w.as_mut()
    {
        let _ = writeln!(w, "{m}");
        let _ = w.flush();
    }
}

fn request(w: &Input, st: &mut State, kind: Kind, method: &str, params: Value) {
    st.next += 1;
    st.ids.insert(st.next, kind);
    write(
        w,
        &json!({"jsonrpc": "2.0", "id": st.next, "method": method, "params": params}),
    );
}

fn texts(v: &Value) -> String {
    match v {
        Value::String(s) => s.clone(),
        Value::Array(a) => a
            .iter()
            .map(texts)
            .filter(|s| !s.is_empty())
            .collect::<Vec<_>>()
            .join("\n"),
        Value::Object(o) => o
            .get("text")
            .and_then(Value::as_str)
            .map(str::to_owned)
            .or_else(|| o.get("content").map(texts))
            .unwrap_or_default(),
        _ => String::new(),
    }
}

/// session/update 翻成畫面的事件。純函式，有測試。
pub fn update(u: &Value) -> Vec<Ev> {
    let id = || u["toolCallId"].as_str().unwrap_or("").to_owned();
    match u["sessionUpdate"].as_str().unwrap_or("") {
        "agent_message_chunk" => texts(&u["content"])
            .chars()
            .next()
            .map_or(vec![], |_| vec![Ev::Text(texts(&u["content"]))]),
        "tool_call" => {
            let mut v = vec![Ev::Tool {
                id: id(),
                name: u["title"]
                    .as_str()
                    .or(u["kind"].as_str())
                    .unwrap_or("tool")
                    .to_owned(),
                input: if u["rawInput"].is_null() {
                    json!({})
                } else {
                    u["rawInput"].clone()
                },
            }];
            v.extend(finished(u));
            v
        }
        "tool_call_update" => finished(u),
        "available_commands_update" => vec![Ev::Init {
            commands: u["availableCommands"]
                .as_array()
                .map(|a| {
                    a.iter()
                        .filter_map(|c| c["name"].as_str())
                        .map(str::to_owned)
                        .collect()
                })
                .unwrap_or_default(),
            model: String::new(),
        }],
        _ => vec![],
    }
}

fn finished(u: &Value) -> Vec<Ev> {
    match u["status"].as_str() {
        Some(s @ ("completed" | "failed")) => {
            let mut out = texts(&u["content"]);
            if out.is_empty() && !u["rawOutput"].is_null() {
                out = texts(&u["rawOutput"]);
                if out.is_empty() {
                    out = u["rawOutput"].to_string();
                }
            }
            vec![Ev::ToolResult {
                id: u["toolCallId"].as_str().unwrap_or("").to_owned(),
                ok: s == "completed",
                output: out,
            }]
        }
        _ => vec![],
    }
}

/// 把這一段回覆的事件加到訊息的 parts 裡
pub(super) fn record(parts: &mut Vec<Value>, ev: &Ev) {
    match ev {
        Ev::Text(t) => match parts.last_mut() {
            Some(p) if p["type"] == "text" => {
                let s = format!("{}{t}", p["text"].as_str().unwrap_or(""));
                p["text"] = json!(s);
            }
            _ => parts.push(json!({"type": "text", "text": t})),
        },
        Ev::Tool { id, name, input } => {
            parts.push(json!({"type": "tool", "id": id, "name": name, "input": input}))
        }
        Ev::ToolResult { id, ok, output } => {
            if let Some(p) = parts
                .iter_mut()
                .find(|p| p["type"] == "tool" && p["id"] == json!(id))
            {
                p["ok"] = json!(ok);
                p["output"] = json!(output);
            }
        }
        _ => {}
    }
}

/// 重播的 session/update 排成整段對話（格式同 history::load）。純函式，有測試。
/// ponytail: 沒有 messageId 時把每一塊當成完整的一則（agy、Copilot 重播時都是這樣）；
/// 要接「重播也一個字一個字來」又不給編號的工具時再改
fn replayed(updates: &[Value]) -> Vec<Value> {
    let mut out: Vec<Value> = vec![];
    let mut before = &Value::Null;
    for u in updates {
        let kind = u["sessionUpdate"].as_str().unwrap_or("");
        let same = before["sessionUpdate"] == kind
            && !u["messageId"].is_null()
            && before["messageId"] == u["messageId"];
        if kind == "user_message_chunk" {
            // Copilot 會把給 AI 看的提醒接在使用者的話後面
            let t = texts(&u["content"]);
            let t = t.split("<system_reminder>").next().unwrap_or("").trim_end();
            if t.is_empty() {
                continue;
            }
            match out.last_mut().filter(|_| same) {
                Some(m) => {
                    let s = format!("{}{t}", m["parts"][0]["text"].as_str().unwrap_or(""));
                    m["parts"][0]["text"] = json!(s);
                }
                None => out.push(json!({"role": "user", "parts": [{"type": "text", "text": t}]})),
            }
        }
        for ev in update(u) {
            if !matches!(ev, Ev::Text(_) | Ev::Tool { .. } | Ev::ToolResult { .. }) {
                continue;
            }
            if out.last().is_none_or(|m| m["role"] != "assistant") {
                out.push(json!({"role": "assistant", "parts": []}));
            }
            let Some(parts) = out.last_mut().and_then(|m| m["parts"].as_array_mut()) else {
                continue;
            };
            let gap = matches!(ev, Ev::Text(_)) && !same && parts.last().is_some_and(|p| p["type"] == "text");
            if gap {
                record(parts, &Ev::Text("\n\n".into()));
            }
            record(parts, &ev);
        }
        before = u;
    }
    out
}

fn spawn(cmd: &mut Command) -> std::io::Result<(Child, ChildStdin, ChildStdout)> {
    cmd.stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    super::claude::own_group(cmd);
    let mut child = cmd.spawn()?;
    match (child.stdin.take(), child.stdout.take()) {
        (Some(i), Some(o)) => Ok((child, i, o)),
        _ => Err(std::io::Error::other("沒有管線")),
    }
}

fn hello() -> Value {
    json!({
        "protocolVersion": 1,
        "clientCapabilities": {"fs": {"readTextFile": false, "writeTextFile": false}, "terminal": false},
        "clientInfo": {"name": "kintoun", "version": env!("CARGO_PKG_VERSION")},
    })
}

/// session/list 的一項；編號怪怪的（會拿去當檔名）就不要。純函式，有測試。
fn listed(s: &Value) -> Option<Item> {
    let id = s["sessionId"].as_str().filter(|i| store::ok(i))?;
    let title = strip_paste(s["title"].as_str().unwrap_or(""));
    let title: String = title.lines().next().unwrap_or("").chars().take(80).collect();
    Some(Item {
        id: id.into(),
        title: if title.is_empty() { id.into() } else { title },
        cwd: s["cwd"].as_str().unwrap_or("").into(),
        time: s["updatedAt"]
            .as_str()
            .and_then(|t| chrono::DateTime::parse_from_rfc3339(t).ok())
            .map_or(0, |t| t.timestamp_millis()),
    })
}

/// 問 AI 工具它自己存了哪些對話（在終端機聊的也算）。會等它啟動，要在背景執行緒叫。
/// 工具不支援列清單就回空的
pub fn list(mut cmd: Command) -> Result<Vec<Item>, String> {
    let (mut child, mut input, out) = spawn(&mut cmd).map_err(|e| e.to_string())?;
    super::claude::last_words(&mut child); // 有人讀，才不會塞住
    let (tx, rx) = mpsc::channel();
    thread::spawn(move || {
        for line in BufReader::new(out).lines().map_while(Result::ok) {
            if tx.send(line).is_err() {
                break;
            }
        }
    });
    // 慢的電腦上 Copilot 第一次啟動要二十幾秒
    let end = Instant::now() + Duration::from_secs(90);
    let mut id = 0;
    let mut ask = |method: &str, params: Value| -> Result<Value, String> {
        id += 1;
        let m = json!({"jsonrpc": "2.0", "id": id, "method": method, "params": params});
        writeln!(input, "{m}").and_then(|()| input.flush()).map_err(|e| e.to_string())?;
        loop {
            let left = end.saturating_duration_since(Instant::now());
            let line = rx.recv_timeout(left).map_err(|_| "沒有回應")?;
            let Ok(mut m) = serde_json::from_str::<Value>(&line) else { continue };
            if m["id"] != json!(id) || m.get("method").is_some() {
                continue;
            }
            return match m["error"]["message"].as_str() {
                Some("Authentication required") => Err("還沒登入".into()),
                Some(e) => Err(e.chars().take(80).collect()),
                None => Ok(m["result"].take()),
            };
        }
    };
    let mut all = || {
        let mut v = vec![];
        if ask("initialize", hello())?["agentCapabilities"]["sessionCapabilities"]["list"].is_null() {
            return Ok(v);
        }
        let mut cursor = Value::Null;
        for _ in 0..50 {
            let p = if cursor.is_null() { json!({}) } else { json!({"cursor": cursor}) };
            let r = ask("session/list", p)?;
            v.extend(r["sessions"].as_array().into_iter().flatten().filter_map(listed));
            cursor = r["nextCursor"].clone();
            if cursor.is_null() {
                break;
            }
        }
        Ok(v)
    };
    let r = all();
    drop(input);
    let _ = child.kill();
    let _ = child.wait();
    r
}

impl Acp {
    /// `cmd` 是 `agy acp` 這類指令；`resume` 有的話接著舊對話（AI 不支援時就開新的）。
    /// `theirs`＝這段對話是 AI 工具自己存的：讀完送出 Ev::History，讀不到就回報錯誤。
    /// `before`＝先前聊過的內容：接不上、只好開新的時，附在第一句前面
    pub fn start(
        mut cmd: Command,
        cwd: &str,
        resume: Option<&str>,
        theirs: bool,
        before: String,
        got: impl Fn(Ev) + Send + 'static,
    ) -> std::io::Result<Self> {
        let (mut child, input, out) = spawn(&mut cmd)?;
        let said = super::claude::last_words(&mut child);
        let w = Arc::new(Mutex::new(Some(input)));
        let st = Arc::new(Mutex::new(State {
            cwd: cwd.to_owned(),
            resume: resume.map(str::to_owned),
            theirs,
            before,
            ..Default::default()
        }));
        if let Ok(mut s) = st.lock() {
            request(&w, &mut s, Kind::Init, "initialize", hello());
        }
        let (w2, st2) = (w.clone(), st.clone());
        thread::spawn(move || {
            for line in BufReader::new(out).lines().map_while(Result::ok) {
                let Ok(m) = serde_json::from_str::<Value>(&line) else {
                    continue;
                };
                for e in handle(&w2, &st2, &m) {
                    got(e);
                }
            }
            got(Ev::Exited(said.get()));
        });
        Ok(Acp { child, w, st })
    }

    pub fn send(&mut self, text: &str, images: Vec<Value>) {
        let mut prompt: Vec<Value> = images
            .into_iter()
            .filter_map(|b| {
                let s = &b["source"];
                Some(json!({"type": "image", "mimeType": s["media_type"].as_str()?, "data": s["data"].as_str()?}))
            })
            .collect();
        prompt.push(json!({"type": "text", "text": text}));
        let Ok(mut s) = self.st.lock() else { return };
        match s.session.clone() {
            Some(id) => request(
                &self.w,
                &mut s,
                Kind::Prompt,
                "session/prompt",
                json!({"sessionId": id, "prompt": prompt}),
            ),
            None => s.queue.push(json!(prompt)),
        }
    }

    /// 回答權限詢問；None = 取消
    pub fn respond(&self, rpc: &Value, option: Option<&str>) {
        let outcome = match option {
            Some(o) => json!({"outcome": "selected", "optionId": o}),
            None => json!({"outcome": "cancelled"}),
        };
        write(
            &self.w,
            &json!({"jsonrpc": "2.0", "id": rpc, "result": {"outcome": outcome}}),
        );
    }
}

impl Acp {
    pub fn kill_tree(&mut self) {
        super::claude::kill_tree(&self.child);
    }
}

impl Drop for Acp {
    fn drop(&mut self) {
        if let Ok(s) = self.st.lock()
            && let Some(id) = &s.session
        {
            write(
                &self.w,
                &json!({"jsonrpc": "2.0", "method": "session/cancel", "params": {"sessionId": id}}),
            );
        }
        if let Ok(mut w) = self.w.lock() {
            *w = None;
        }
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

fn handle(w: &Input, st: &Arc<Mutex<State>>, m: &Value) -> Vec<Ev> {
    let Ok(mut s) = st.lock() else { return vec![] };
    // AI 那邊來的請求
    if let Some(method) = m["method"].as_str() {
        if method == "session/update" {
            return if s.loading {
                if s.theirs {
                    s.replay.push(m["params"]["update"].clone());
                }
                vec![]
            } else {
                update(&m["params"]["update"])
            };
        }
        if m.get("id").is_none() {
            return vec![];
        }
        if method == "session/request_permission" {
            let p = &m["params"];
            let pick = |kind: &str| {
                p["options"]
                    .as_array()?
                    .iter()
                    .find(|o| o["kind"] == kind)?["optionId"]
                    .as_str()
                    .map(str::to_owned)
            };
            let tc = &p["toolCall"];
            return vec![Ev::AcpAsk {
                rpc: m["id"].clone(),
                tool: tc["title"]
                    .as_str()
                    .or(tc["kind"].as_str())
                    .unwrap_or("tool")
                    .to_owned(),
                input: if tc["rawInput"].is_null() {
                    json!({})
                } else {
                    tc["rawInput"].clone()
                },
                allow: pick("allow_once").or_else(|| pick("allow_always")),
                always: pick("allow_always"),
                reject: pick("reject_once").or_else(|| pick("reject_always")),
            }];
        }
        write(
            w,
            &json!({"jsonrpc": "2.0", "id": m["id"], "error": {"code": -32601, "message": "not supported"}}),
        );
        return vec![];
    }
    // 我們送出的請求的回覆
    let Some(id) = m["id"].as_u64() else {
        return vec![];
    };
    let Some(kind) = s.ids.remove(&id) else {
        return vec![];
    };
    let err = m
        .get("error")
        .map(|e| e["message"].as_str().unwrap_or("error").to_owned());
    let cwd = s.cwd.clone();
    match kind {
        Kind::Init => {
            if let Some(e) = err {
                return vec![Ev::Done {
                    cost: 0.0,
                    error: Some(e),
                }];
            }
            let can_load = m["result"]["agentCapabilities"]["loadSession"] == true;
            match s.resume.clone().filter(|_| can_load) {
                Some(r) => {
                    s.loading = true;
                    request(
                        w,
                        &mut s,
                        Kind::Load,
                        "session/load",
                        json!({"sessionId": r, "cwd": cwd, "mcpServers": []}),
                    );
                }
                None if s.theirs => {
                    return vec![Ev::Done {
                        cost: 0.0,
                        error: Some("這個工具不支援打開舊對話".into()),
                    }];
                }
                None => request(
                    w,
                    &mut s,
                    Kind::New,
                    "session/new",
                    json!({"cwd": cwd, "mcpServers": []}),
                ),
            }
            vec![]
        }
        Kind::Load if err.is_some() && !s.theirs => {
            s.loading = false;
            request(
                w,
                &mut s,
                Kind::New,
                "session/new",
                json!({"cwd": cwd, "mcpServers": []}),
            );
            vec![]
        }
        Kind::New | Kind::Load => {
            s.loading = false;
            if let Some(e) = err {
                return vec![Ev::Done {
                    cost: 0.0,
                    error: Some(e),
                }];
            }
            let sid = if kind == Kind::Load {
                s.resume.clone().unwrap_or_default()
            } else {
                m["result"]["sessionId"].as_str().unwrap_or("").to_owned()
            };
            s.session = Some(sid.clone());
            let before = std::mem::take(&mut s.before);
            let lost = kind == Kind::New && !before.is_empty();
            if lost && let Some(p) = s.queue.first_mut().and_then(Value::as_array_mut) {
                p.insert(0, json!({"type": "text", "text": before}));
            }
            for p in std::mem::take(&mut s.queue) {
                request(
                    w,
                    &mut s,
                    Kind::Prompt,
                    "session/prompt",
                    json!({"sessionId": sid, "prompt": p}),
                );
            }
            let mut v = vec![Ev::Session(sid)];
            if lost {
                v.push(Ev::Note("接不上之前的對話，已經把前面的內容附給 AI".into()));
            }
            if s.theirs {
                v.push(Ev::History(replayed(&std::mem::take(&mut s.replay))));
            }
            v
        }
        Kind::Prompt => vec![Ev::Done {
            cost: 0.0,
            error: err,
        }],
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn replay_becomes_messages() {
        let say = |k: &str, id: Value, t: &str| json!({"sessionUpdate": k, "messageId": id, "content": {"type": "text", "text": t}});
        let (u, a) = ("user_message_chunk", "agent_message_chunk");
        let m = replayed(&[
            say(u, Value::Null, "問一\n<system_reminder>\n給 AI 的\n</system_reminder>"),
            say(u, Value::Null, ""), // 附的圖片
            say(a, json!("s1"), "答"),
            say(a, json!("s1"), "一"),
            say(a, json!("s2"), "第二段"),
            json!({"sessionUpdate": "tool_call", "toolCallId": "t", "title": "看檔案", "status": "pending"}),
            json!({"sessionUpdate": "tool_call_update", "toolCallId": "t", "status": "failed", "rawOutput": "沒有"}),
            json!({"sessionUpdate": "usage_update", "used": 1}),
            say(u, Value::Null, "問二"),
            say(u, Value::Null, "問三"),
        ]);
        assert_eq!(
            json!(m),
            json!([
                {"role": "user", "parts": [{"type": "text", "text": "問一"}]},
                {"role": "assistant", "parts": [
                    {"type": "text", "text": "答一\n\n第二段"},
                    {"type": "tool", "id": "t", "name": "看檔案", "input": {}, "ok": false, "output": "沒有"},
                ]},
                {"role": "user", "parts": [{"type": "text", "text": "問二"}]},
                {"role": "user", "parts": [{"type": "text", "text": "問三"}]},
            ])
        );
    }

    #[test]
    fn reads_session_list() {
        let i = listed(&json!({"sessionId": "a-1", "cwd": "C:\\x", "title": "標題\n第二行", "updatedAt": "1970-01-01T00:00:01.5Z"})).unwrap();
        assert_eq!((i.title.as_str(), i.time), ("標題", 1500));
        assert_eq!(listed(&json!({"sessionId": "a-1"})).unwrap().title, "a-1");
        assert!(listed(&json!({"sessionId": "../a"})).is_none());
    }

    #[test]
    fn reads_acp_updates() {
        assert_eq!(
            update(
                &json!({"sessionUpdate": "agent_message_chunk", "content": {"type": "text", "text": "hi"}})
            ),
            vec![Ev::Text("hi".into())]
        );
        assert_eq!(
            update(
                &json!({"sessionUpdate": "tool_call", "toolCallId": "t1", "title": "Run ls", "kind": "execute", "status": "pending", "rawInput": {"command": "ls"}})
            ),
            vec![Ev::Tool {
                id: "t1".into(),
                name: "Run ls".into(),
                input: json!({"command": "ls"})
            }]
        );
        assert_eq!(
            update(
                &json!({"sessionUpdate": "tool_call_update", "toolCallId": "t1", "status": "completed", "content": [{"type": "content", "content": {"type": "text", "text": "a.txt"}}]})
            ),
            vec![Ev::ToolResult {
                id: "t1".into(),
                ok: true,
                output: "a.txt".into()
            }]
        );
        assert!(update(&json!({"sessionUpdate": "tool_call_update", "toolCallId": "t1", "status": "in_progress"})).is_empty());
        assert_eq!(
            update(
                &json!({"sessionUpdate": "available_commands_update", "availableCommands": [{"name": "plan"}]})
            ),
            vec![Ev::Init {
                commands: vec!["plan".into()],
                model: String::new()
            }]
        );
    }
}
