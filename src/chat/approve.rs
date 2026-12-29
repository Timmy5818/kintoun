//! AI 要執行指令、改檔案時，先問使用者。
//!
//! Claude Code 的 `--permission-prompt-tool` 會呼叫一個 MCP 工具來決定要不要放行。
//! 這個工具就是我們自己（`kintoun --perm-mcp <port> <token>`，由 claude 啟動），
//! 它再用本機 TCP 問聊天視窗的管家，管家把問題顯示在畫面上，等使用者按「允許／拒絕」。
//! 只聽 127.0.0.1，而且要對上每次隨機產生的通行碼，別的程式冒充不了。

use serde_json::{Value, json};
use std::{
    io::{BufRead, BufReader, Write},
    net::{Ipv4Addr, TcpListener, TcpStream},
    thread,
};

pub const TOOL: &str = "mcp__kintoun__approve";

/// 一個等待回答的問題
pub struct Ask {
    pub tool: String,
    pub input: Value,
    pub stream: TcpStream,
}

/// 管家這端：開一個只給本機的門，收到問題就交給 `got`
pub struct Gate {
    pub port: u16,
    pub token: String,
}

impl Gate {
    pub fn open(got: impl Fn(Ask) + Send + 'static) -> std::io::Result<Self> {
        let l = TcpListener::bind((Ipv4Addr::LOCALHOST, 0))?;
        let port = l.local_addr()?.port();
        let token = random_token();
        let t = token.clone();
        thread::spawn(move || {
            for s in l.incoming().flatten() {
                let mut line = String::new();
                // 連進來卻不說話的：最多等 3 秒，不然後面的權限詢問全部卡住
                let _ = s.set_read_timeout(Some(std::time::Duration::from_secs(3)));
                let Ok(mut r) = s.try_clone().map(BufReader::new) else {
                    continue;
                };
                if r.read_line(&mut line).is_err() {
                    continue;
                }
                let _ = s.set_read_timeout(None);
                let Ok(v) = serde_json::from_str::<Value>(&line) else {
                    continue;
                };
                if v["token"].as_str() != Some(t.as_str()) {
                    continue; // 通行碼不對，直接關掉
                }
                got(Ask {
                    tool: v["tool"].as_str().unwrap_or("").to_owned(),
                    input: v["input"].clone(),
                    stream: s,
                });
            }
        });
        Ok(Gate { port, token })
    }

    /// 給 claude 的 `--mcp-config`
    pub fn mcp_config(&self) -> Option<String> {
        let exe = std::env::current_exe().ok()?;
        Some(
            json!({"mcpServers": {"kintoun": {
                "type": "stdio",
                "command": exe,
                "args": ["--perm-mcp", self.port.to_string(), self.token],
            }}})
            .to_string(),
        )
    }
}

impl Ask {
    /// 回答：允許（照原本的輸入執行）或拒絕
    pub fn answer(mut self, allow: bool) {
        let r = if allow {
            json!({"behavior": "allow", "updatedInput": self.input})
        } else {
            json!({"behavior": "deny", "message": "使用者拒絕了這個動作"})
        };
        let _ = writeln!(self.stream, "{r}");
    }
}

fn random_token() -> String {
    use std::hash::{BuildHasher, Hasher};
    let mut out = String::new();
    for i in 0..4u64 {
        let mut h = std::collections::hash_map::RandomState::new().build_hasher();
        h.write_u64(i ^ std::process::id() as u64);
        h.write_u128(
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .map_or(0, |d| d.as_nanos()),
        );
        out.push_str(&format!("{:016x}", h.finish()));
    }
    out
}

/// MCP 伺服器這端（`kintoun --perm-mcp <port> <token>`）：claude 用標準輸入／輸出和它說 JSON-RPC
pub fn serve(port: &str, token: &str) {
    let port: u16 = port.parse().unwrap_or(0);
    let stdin = std::io::stdin();
    let mut out = std::io::stdout();
    for line in stdin.lock().lines().map_while(Result::ok) {
        let Ok(m) = serde_json::from_str::<Value>(&line) else {
            continue;
        };
        let Some(id) = m.get("id").cloned() else {
            continue;
        }; // 通知不用回
        let result = match m["method"].as_str().unwrap_or("") {
            "initialize" => json!({
                "protocolVersion": m["params"]["protocolVersion"].as_str().unwrap_or("2025-06-18"),
                "capabilities": {"tools": {}},
                "serverInfo": {"name": "kintoun", "version": env!("CARGO_PKG_VERSION")},
            }),
            "tools/list" => json!({"tools": [{
                "name": "approve",
                "description": "Ask the Kumohane AI user whether a tool call may run.",
                "inputSchema": {
                    "type": "object",
                    "properties": {
                        "tool_name": {"type": "string"},
                        "input": {"type": "object"},
                        "tool_use_id": {"type": "string"},
                    },
                    "required": ["tool_name", "input"],
                },
            }]}),
            "tools/call" => {
                let a = &m["params"]["arguments"];
                let answer = ask(port, token, a).unwrap_or_else(|| {
                    json!({"behavior": "deny", "message": "聊天視窗沒有回應"}).to_string()
                });
                json!({"content": [{"type": "text", "text": answer}]})
            }
            "ping" => json!({}),
            _ => {
                let e = json!({"jsonrpc": "2.0", "id": id, "error": {"code": -32601, "message": "method not found"}});
                let _ = writeln!(out, "{e}");
                let _ = out.flush();
                continue;
            }
        };
        let _ = writeln!(
            out,
            "{}",
            json!({"jsonrpc": "2.0", "id": id, "result": result})
        );
        let _ = out.flush();
    }
}

fn ask(port: u16, token: &str, a: &Value) -> Option<String> {
    let mut s = TcpStream::connect((Ipv4Addr::LOCALHOST, port)).ok()?;
    let q = json!({"token": token, "tool": a["tool_name"], "input": a["input"]});
    writeln!(s, "{q}").ok()?;
    let mut line = String::new();
    BufReader::new(s).read_line(&mut line).ok()?;
    let line = line.trim();
    (!line.is_empty()).then(|| line.to_owned())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::mpsc;

    #[test]
    fn asks_through_the_gate() {
        let (tx, rx) = mpsc::channel();
        let g = Gate::open(move |a| {
            let _ = tx.send(a);
        })
        .unwrap();
        let (port, token) = (g.port, g.token.clone());
        let h = thread::spawn(move || {
            ask(
                port,
                &token,
                &json!({"tool_name": "Bash", "input": {"command": "ls"}}),
            )
        });
        let a = rx.recv().unwrap();
        assert_eq!(a.tool, "Bash");
        a.answer(true);
        let r: Value = serde_json::from_str(&h.join().unwrap().unwrap()).unwrap();
        assert_eq!(r["behavior"], "allow");
        assert_eq!(r["updatedInput"]["command"], "ls");
        // 通行碼不對的不會被理
        assert!(ask(g.port, "wrong", &json!({"tool_name": "Bash", "input": {}})).is_none());
    }
}
