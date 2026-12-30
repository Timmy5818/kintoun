//! 接 Claude Code：啟動使用者自己裝好、登入好的 `claude`（不修改、不碰登入資料），
//! 用 stream-json 一行一個 JSON 收發。官方條款：第三方程式不能用 Agent SDK 拿訂閱帳號，
//! 所以這裡只啟動原本的指令。

use serde_json::{Value, json};
use std::{
    io::{BufRead, BufReader, Write},
    path::{Path, PathBuf},
    process::{Child, ChildStdin, Command, Stdio},
    sync::{Arc, Mutex},
    thread,
};

/// 畫面只認這幾種事件；之後其他 AI 也轉成一樣的
#[derive(Debug, Clone, PartialEq)]
pub enum Ev {
    /// 這次對話的編號（新對話第一次才知道）
    Session(String),
    /// 啟動資訊：可用的斜線指令、實際用的模型
    Init {
        commands: Vec<String>,
        model: String,
    },
    /// 回覆一個字一個字出來
    Text(String),
    Tool {
        id: String,
        name: String,
        input: Value,
    },
    ToolResult {
        id: String,
        ok: bool,
        output: String,
    },
    /// 上下文用量（token）
    Usage(u64),
    /// 每個模型的上下文上限
    Windows(Vec<(String, u64)>),
    /// 這一輪結束
    Done { cost: f64, error: Option<String> },
    /// AI 工具重播的整段舊對話（ACP；格式同 history::load）
    History(Vec<Value>),
    /// 程式結束了（被停止、出錯、或輸入關了）；有的話附上它最後說的錯誤
    Exited(Option<String>),
    /// 要讓使用者知道的事（右下角的小提示）
    Note(String),
    /// ACP 的權限詢問：要回給 AI 的編號，以及「允許／都允許／拒絕」各自的選項編號
    AcpAsk {
        rpc: Value,
        tool: String,
        input: Value,
        allow: Option<String>,
        always: Option<String>,
        reject: Option<String>,
    },
}

impl Ev {
    pub fn to_json(&self) -> Value {
        match self {
            Ev::Session(id) => json!({"kind": "session", "id": id}),
            Ev::Init { commands, model } => {
                json!({"kind": "init", "commands": commands, "model": model})
            }
            Ev::Text(t) => json!({"kind": "text", "text": t}),
            Ev::Tool { id, name, input } => {
                json!({"kind": "tool", "id": id, "name": name, "input": input})
            }
            Ev::ToolResult { id, ok, output } => {
                json!({"kind": "toolResult", "id": id, "ok": ok, "output": output})
            }
            Ev::Usage(n) => json!({"kind": "usage", "used": n}),
            Ev::Done { cost, error } => json!({"kind": "done", "cost": cost, "error": error}),
            Ev::Windows(_) => json!({"kind": "windows"}), // 管家自己處理，不會送到畫面
            Ev::History(_) => json!({"kind": "history"}), // 管家自己處理，不會送到畫面
            Ev::Exited(_) => json!({"kind": "exited"}),
            Ev::Note(t) => json!({"kind": "note", "text": t}), // 管家自己處理，不會送到畫面
            Ev::AcpAsk { tool, input, .. } => json!({"kind": "ask", "tool": tool, "input": input}),
        }
    }
}

/// 工具結果可能是字串，也可能是一串 {type:text}
pub fn result_text(v: &Value) -> String {
    match v {
        Value::String(s) => s.clone(),
        Value::Array(a) => a
            .iter()
            .filter_map(|b| b.get("text").and_then(Value::as_str))
            .collect::<Vec<_>>()
            .join("\n"),
        _ => String::new(),
    }
}

/// 把 claude 的一行輸出翻成畫面看得懂的事件。純函式，有測試。
pub fn parse(v: &Value) -> Vec<Ev> {
    let s = |k: &str| v.get(k).and_then(Value::as_str).unwrap_or("");
    let content = || {
        v.pointer("/message/content")
            .and_then(Value::as_array)
            .cloned()
            .unwrap_or_default()
    };
    match s("type") {
        "system" if s("subtype") == "init" => vec![
            Ev::Session(s("session_id").into()),
            Ev::Init {
                commands: v["slash_commands"]
                    .as_array()
                    .map(|a| {
                        a.iter()
                            .filter_map(Value::as_str)
                            .map(str::to_owned)
                            .collect()
                    })
                    .unwrap_or_default(),
                model: s("model").into(),
            },
        ],
        "stream_event" => {
            let e = &v["event"];
            if e["type"] == "content_block_delta" && e["delta"]["type"] == "text_delta" {
                e["delta"]["text"]
                    .as_str()
                    .map(|t| vec![Ev::Text(t.into())])
                    .unwrap_or_default()
            } else {
                vec![]
            }
        }
        // 子代理的訊息先不顯示
        "assistant" if v["parent_tool_use_id"].is_null() => content()
            .iter()
            .filter(|b| b["type"] == "tool_use")
            .map(|b| Ev::Tool {
                id: b["id"].as_str().unwrap_or("").into(),
                name: b["name"].as_str().unwrap_or("").into(),
                input: b["input"].clone(),
            })
            .chain(super::history::usage(&v["message"]).map(Ev::Usage))
            .collect(),
        "user" if v["parent_tool_use_id"].is_null() => content()
            .iter()
            .filter(|b| b["type"] == "tool_result")
            .map(|b| Ev::ToolResult {
                id: b["tool_use_id"].as_str().unwrap_or("").into(),
                ok: b["is_error"] != true,
                output: result_text(&b["content"]),
            })
            .collect(),
        "result" => {
            // 每個模型真正的上下文上限
            let w: Vec<_> = v["modelUsage"].as_object().into_iter().flatten()
                .filter_map(|(m, u)| Some((m.clone(), u["contextWindow"].as_u64().filter(|n| *n > 0)?)))
                .collect();
            let done = Ev::Done {
                cost: v["total_cost_usd"].as_f64().unwrap_or(0.0),
                error: (v["is_error"] == true).then(|| {
                    v["result"]
                        .as_str()
                        .or_else(|| v["subtype"].as_str())
                        .unwrap_or("error")
                        .to_owned()
                }),
            };
            (!w.is_empty()).then_some(Ev::Windows(w)).into_iter().chain([done]).collect()
        }
        _ => vec![],
    }
}

/// 找 `claude`：從選單列或 Finder 打開的程式，PATH 只有系統路徑，所以多找幾個常見位置
pub fn bin() -> Option<PathBuf> {
    let name = if cfg!(windows) {
        "claude.exe"
    } else {
        "claude"
    };
    let mut dirs: Vec<PathBuf> = std::env::var_os("PATH")
        .map(|p| std::env::split_paths(&p).collect())
        .unwrap_or_default();
    if let Some(h) = dirs::home_dir() {
        dirs.extend([
            h.join(".local/bin"),
            h.join(".claude/local"),
            h.join(".npm-global/bin"),
        ]);
    }
    dirs.extend(["/usr/local/bin".into(), "/opt/homebrew/bin".into()]);
    if cfg!(windows)
        && let Some(a) = dirs::data_dir()
    {
        dirs.push(a.join("npm"));
    }
    let names: &[&str] = if cfg!(windows) {
        &[name, "claude.cmd"]
    } else {
        &[name]
    };
    dirs.into_iter()
        .flat_map(|d| names.iter().map(move |n| d.join(n)))
        .find(|p| p.is_file())
}

/// 使用者平常終端機的 PATH，讓 claude 執行指令時找得到工具（macOS 從 Finder 打開時 PATH 很短）
pub fn login_path() -> Option<String> {
    if cfg!(windows) {
        return None;
    }
    let sh = std::env::var("SHELL").unwrap_or_else(|_| "/bin/zsh".into());
    let out = Command::new(sh)
        .args(["-lc", "printf %s \"$PATH\""])
        .output()
        .ok()?;
    let p = String::from_utf8(out.stdout).ok()?;
    (!p.is_empty()).then_some(p)
}

/// 啟動時的選項：模型、思考強度、權限模式、權限詢問要交給誰
#[derive(Default, Clone)]
pub struct Opts {
    pub model: Option<String>,
    pub effort: Option<String>,
    pub mode: Option<String>,
    /// 權限詢問用的 MCP 設定（JSON）；None = 照 Claude Code 自己的設定
    pub mcp: Option<String>,
}

/// 一個正在跑的 claude。輸入保持開著，同一個對話可以一直傳下去。
pub struct Run {
    child: Child,
    input: ChildStdin,
}

/// claude 的參數（本機和遠端共用）
pub fn args(resume: Option<&str>, opts: &Opts) -> Vec<String> {
    let mut a: Vec<String> = [
        "-p",
        "--input-format",
        "stream-json",
        "--output-format",
        "stream-json",
        "--verbose",
        "--include-partial-messages",
    ]
    .map(String::from)
    .into();
    let mut kv = |k: &str, v: &Option<String>| {
        if let Some(v) = v {
            a.push(k.into());
            a.push(v.clone());
        }
    };
    kv("--resume", &resume.map(str::to_owned));
    kv("--model", &opts.model);
    kv("--effort", &opts.effort);
    kv("--permission-mode", &opts.mode);
    if let Some(cfg) = &opts.mcp {
        a.extend([
            "--mcp-config".into(),
            cfg.clone(),
            "--permission-prompt-tool".into(),
            super::approve::TOOL.into(),
        ]);
    }
    a
}

impl Run {
    /// 本機的 claude
    pub fn start(
        cwd: &Path,
        resume: Option<&str>,
        path: Option<&str>,
        opts: &Opts,
        got: impl Fn(Ev) + Send + 'static,
    ) -> std::io::Result<Self> {
        let exe =
            bin().ok_or_else(|| std::io::Error::other("找不到 claude，請先安裝 Claude Code"))?;
        let mut c = Command::new(exe);
        c.current_dir(cwd).args(args(resume, opts));
        if let Some(p) = path {
            c.env("PATH", p);
        }
        Self::spawn(c, got)
    }

    /// 啟動已經準備好的指令（本機 claude，或 ssh 到遠端跑 claude）
    pub fn spawn(mut c: Command, got: impl Fn(Ev) + Send + 'static) -> std::io::Result<Self> {
        c.stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped());
        own_group(&mut c);
        let mut child = c.spawn()?;
        let said = last_words(&mut child);
        let (Some(input), Some(out)) = (child.stdin.take(), child.stdout.take()) else {
            return Err(std::io::Error::other("沒有管線"));
        };
        thread::spawn(move || {
            for line in BufReader::new(out).lines().map_while(Result::ok) {
                if let Ok(v) = serde_json::from_str::<Value>(&line) {
                    for e in parse(&v) {
                        got(e);
                    }
                }
            }
            got(Ev::Exited(said.get()));
        });
        Ok(Run { child, input })
    }

    /// 回答到一半換權限：馬上套用，不用重開。Claude Code 不接受時（例如中途改成略過權限）等下次啟動
    pub fn set_mode(&mut self, mode: &str) {
        let m = json!({"type": "control_request", "request_id": "mode", "request": {"subtype": "set_permission_mode", "mode": mode}});
        let _ = writeln!(self.input, "{m}").and_then(|()| self.input.flush());
    }

    /// 傳一則訊息；`blocks` 是已經做好的圖片區塊
    pub fn send(&mut self, text: &str, blocks: Vec<Value>) -> std::io::Result<()> {
        let mut content = blocks;
        content.push(json!({"type": "text", "text": text}));
        let m = json!({"type": "user", "message": {"role": "user", "content": content}});
        let mut b = serde_json::to_vec(&m)?;
        b.push(b'\n');
        self.input.write_all(&b)?;
        self.input.flush()
    }
}

impl Run {
    pub fn kill_tree(&mut self) {
        kill_tree(&self.child);
    }
}

/// AI 工具最後在錯誤輸出說的幾行：連不上、沒登入、找不到指令…結束時拿來告訴使用者
pub struct Said(Arc<Mutex<Vec<String>>>);

impl Said {
    pub fn get(&self) -> Option<String> {
        thread::sleep(std::time::Duration::from_millis(100)); // 兩條管線不是同時讀完的
        let v = self.0.lock().ok()?;
        (!v.is_empty()).then(|| v.join("\n").chars().take(600).collect())
    }
}

pub fn last_words(child: &mut Child) -> Said {
    let said = Said(Arc::default());
    if let Some(e) = child.stderr.take() {
        let v = said.0.clone();
        thread::spawn(move || {
            for l in BufReader::new(e).split(b'\n').map_while(Result::ok) {
                let l = String::from_utf8_lossy(&l).trim().to_owned();
                if let Ok(mut v) = v.lock()
                    && !l.is_empty()
                {
                    v.push(l);
                    let n = v.len().saturating_sub(3);
                    v.drain(..n);
                }
            }
        });
    }
    said
}

/// 啟動前的準備：Windows 不要跳出黑色主控台；macOS 自成一組
pub fn own_group(c: &mut Command) {
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        c.creation_flags(0x0800_0000);
    }
    #[cfg(unix)]
    {
        use std::os::unix::process::CommandExt;
        c.process_group(0);
    }
}

/// 按停止：連它正在跑的指令一起關掉。只在回答到一半時用；
/// 平常關掉聊天時不用，不然 AI 幫忙打開、使用者還在用的程式也會被關
pub fn kill_tree(child: &Child) {
    let id = child.id();
    let mut c;
    #[cfg(windows)]
    {
        c = Command::new("taskkill");
        c.args(["/T", "/F", "/PID", &id.to_string()]);
        use std::os::windows::process::CommandExt;
        c.creation_flags(0x0800_0000);
    }
    #[cfg(unix)]
    {
        c = Command::new("/bin/kill");
        c.args(["-KILL", "--", &format!("-{id}")]);
        c.args(descendants(id).iter().map(u32::to_string));
    }
    let _ = c.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).status();
}

/// 這個程序底下的所有程序。Claude Code 會讓每個指令自成一組，只關自己那一組會漏掉它們
#[cfg(unix)]
fn descendants(id: u32) -> Vec<u32> {
    let out = Command::new("/bin/ps").args(["-axo", "pid=,ppid="]).output();
    let all: Vec<(u32, u32)> = String::from_utf8_lossy(&out.map(|o| o.stdout).unwrap_or_default())
        .lines()
        .filter_map(|l| {
            let mut n = l.split_whitespace().map(str::parse);
            Some((n.next()?.ok()?, n.next()?.ok()?))
        })
        .collect();
    let mut found = vec![id];
    let mut i = 0;
    while i < found.len() {
        let me = found[i];
        found.extend(all.iter().filter(|p| p.1 == me && p.0 != me).map(|p| p.0));
        i += 1;
    }
    found.split_off(1)
}

impl Drop for Run {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn attachments_the_ai_can_read() {
        let d = std::env::temp_dir().join(format!("kintoun-attach-{}", std::process::id()));
        std::fs::create_dir_all(&d).unwrap();
        let f = |n: &str, b: &[u8]| {
            std::fs::write(d.join(n), b).unwrap();
            d.join(n).to_string_lossy().into_owned()
        };
        let v = [f("a.png", b"x"), f("b.txt", "內容".as_bytes()), f("c.bin", &[0xff, 0xfe, 0])];
        let (t, pics, lost) = attach(&v, "看", true);
        assert!(pics.len() == 1 && lost.is_empty() && t.contains(&v[1]) && t.contains(&v[2]));
        let (t, pics, lost) = attach(&v, "看", false);
        assert!(pics.len() == 1 && lost == ["c.bin"] && t.contains("內容") && !t.contains(&v[1]));
        let _ = std::fs::remove_dir_all(d);
    }

    #[cfg(unix)]
    #[test]
    fn stopping_also_stops_its_commands() {
        let mut c = Command::new("sh");
        // set -m：指令自成一組，跟 Claude Code 一樣
        c.args(["-c", "set -m; sh -c 'sleep 30 & echo $!; wait' & wait"]).stdout(Stdio::piped());
        own_group(&mut c);
        let mut k = c.spawn().unwrap();
        let mut l = String::new();
        BufReader::new(k.stdout.take().unwrap()).read_line(&mut l).unwrap();
        kill_tree(&k);
        k.wait().unwrap();
        thread::sleep(std::time::Duration::from_millis(300));
        assert!(!Command::new("/bin/kill").args(["-0", l.trim()]).stderr(Stdio::null()).status().unwrap().success());
    }

    fn p(s: &str) -> Vec<Ev> {
        parse(&serde_json::from_str(s).unwrap())
    }

    #[test]
    fn reads_claude_stream() {
        assert_eq!(
            p(
                r#"{"type":"system","subtype":"init","session_id":"abc","tools":[],"slash_commands":["compact","clear"],"model":"m"}"#
            ),
            vec![
                Ev::Session("abc".into()),
                Ev::Init {
                    commands: vec!["compact".into(), "clear".into()],
                    model: "m".into()
                }
            ]
        );
        assert_eq!(
            p(
                r#"{"type":"stream_event","event":{"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"hi"}}}"#
            ),
            vec![Ev::Text("hi".into())]
        );
        // 思考內容和工具輸入的片段不顯示
        assert!(p(r#"{"type":"stream_event","event":{"type":"content_block_delta","delta":{"type":"thinking_delta","thinking":"x"}}}"#).is_empty());
        assert!(p(r#"{"type":"stream_event","event":{"type":"content_block_delta","delta":{"type":"input_json_delta","partial_json":"{"}}}"#).is_empty());
        // 完整的文字訊息不重複送（已經逐字送過）
        assert!(p(r#"{"type":"assistant","parent_tool_use_id":null,"message":{"content":[{"type":"text","text":"hi"}]}}"#).is_empty());
        assert_eq!(
            p(
                r#"{"type":"assistant","parent_tool_use_id":null,"message":{"content":[{"type":"tool_use","id":"t1","name":"Bash","input":{"command":"echo ok"}}]}}"#
            ),
            vec![Ev::Tool {
                id: "t1".into(),
                name: "Bash".into(),
                input: json!({"command":"echo ok"})
            }]
        );
        assert_eq!(
            p(
                r#"{"type":"user","parent_tool_use_id":null,"message":{"content":[{"tool_use_id":"t1","type":"tool_result","content":"ok","is_error":false}]}}"#
            ),
            vec![Ev::ToolResult {
                id: "t1".into(),
                ok: true,
                output: "ok".into()
            }]
        );
        assert_eq!(
            p(
                r#"{"type":"user","parent_tool_use_id":null,"message":{"content":[{"tool_use_id":"t2","type":"tool_result","content":[{"type":"text","text":"a"},{"type":"text","text":"b"}],"is_error":true}]}}"#
            ),
            vec![Ev::ToolResult {
                id: "t2".into(),
                ok: false,
                output: "a\nb".into()
            }]
        );
        // 子代理的不顯示
        assert!(p(r#"{"type":"assistant","parent_tool_use_id":"t9","message":{"content":[{"type":"tool_use","id":"x","name":"Read","input":{}}]}}"#).is_empty());
        assert_eq!(
            p(
                r#"{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"session_id":"abc"}"#
            ),
            vec![Ev::Done {
                cost: 0.5,
                error: None
            }]
        );
        assert_eq!(
            p(r#"{"type":"result","is_error":false,"total_cost_usd":0,"modelUsage":{"claude-x[1m]":{"contextWindow":1000000},"y":{}}}"#)[0],
            Ev::Windows(vec![("claude-x[1m]".into(), 1_000_000)])
        );
        assert_eq!(
            p(r#"{"type":"result","subtype":"error_during_execution","is_error":true}"#),
            vec![Ev::Done {
                cost: 0.0,
                error: Some("error_during_execution".into())
            }]
        );
    }
}

/// 附件：圖片做成圖片區塊（AI 看得到）。其他檔案：AI 在這台電腦上（`local`）就列出路徑讓它自己去讀；
/// 讀不到這台電腦的（SSH、AI 網址）就把文字檔的內容放進訊息，放不進去的列在第三個回傳值，要告訴使用者
pub fn attach(files: &[String], text: &str, local: bool) -> (String, Vec<Value>, Vec<String>) {
    use base64::Engine;
    let (mut blocks, mut paths, mut inline, mut lost) = (vec![], vec![], String::new(), vec![]);
    for f in files {
        let p = Path::new(f);
        let ext = p
            .extension()
            .and_then(|e| e.to_str())
            .unwrap_or("")
            .to_ascii_lowercase();
        let mime = match ext.as_str() {
            "png" => Some("image/png"),
            "jpg" | "jpeg" => Some("image/jpeg"),
            "gif" => Some("image/gif"),
            "webp" => Some("image/webp"),
            _ => None,
        };
        let size = std::fs::metadata(p).map_or(u64::MAX, |m| m.len());
        let name = p.file_name().map_or(f.clone(), |n| n.to_string_lossy().into_owned());
        if let Some(m) = mime
            && size <= 5 << 20
            && let Ok(b) = std::fs::read(p)
        {
            blocks.push(json!({"type": "image", "source": {
                "type": "base64", "media_type": m,
                "data": base64::engine::general_purpose::STANDARD.encode(b),
            }}));
        } else if local {
            paths.push(f);
        } else if size <= 200 << 10
            && let Ok(t) = std::fs::read_to_string(p)
        {
            inline.push_str(&format!("\n\n附件 {name}：\n````\n{}\n````", t.trim_end()));
        } else {
            lost.push(name);
        }
    }
    let mut t = format!("{text}{inline}");
    if !paths.is_empty() {
        t.push_str("\n\n附件：\n");
        for o in paths {
            t.push_str(&format!("- {o}\n"));
        }
    }
    (t, blocks, lost)
}
