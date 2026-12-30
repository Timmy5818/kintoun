//! SSH 遠端：在 VPS 等主機上跑那台已經裝好、登入好的 Claude Code。
//!
//! 不是開終端機：字在本機打完才整段送出，回覆用 stream-json 傳回來在本機畫，所以不會卡。
//! 連線設定（跳板、金鑰）沿用使用者自己的 `~/.ssh/config`；這裡只加 `-J` 跳板這個選項。

use super::{approve, claude, history};
use serde_json::{Value, json};
use std::process::Command;

#[derive(Clone, Debug)]
pub struct Ssh {
    /// `user@host` 或 `~/.ssh/config` 裡的別名
    pub host: String,
    /// 跳板主機（`ssh -J`），可以空白
    pub jump: Option<String>,
}

/// 單引號包起來給遠端的 shell
pub fn sq(s: &str) -> String {
    format!("'{}'", s.replace('\'', r"'\''"))
}

/// 跑完再印出結束代碼。放在子 shell 裡：指令自己 `exit` 也印得到
fn with_code(script: &str) -> String {
    format!("(\n{script}\n)\nc=$?; echo; echo __EXIT=$c")
}

/// 遠端的資料夾：開頭的 `~` 要留在引號外面，shell 才會換成家目錄
fn dir(p: &str) -> String {
    match p.strip_prefix('~') {
        Some("") => "~".into(),
        Some(rest) if rest.starts_with('/') => format!("~/{}", sq(&rest[1..])),
        _ => sq(p),
    }
}

fn id_ok(id: &str) -> bool {
    !id.is_empty() && id.chars().all(|c| c.is_ascii_alphanumeric() || c == '-')
}

/// 遠端的權限詢問小幫手：Python 寫的 MCP 伺服器，透過 SSH 反向通道回來問聊天視窗。
/// 遠端沒有 python3 時，需要詢問的動作會被拒絕（不會自己放行）。
const PY_MCP: &str = r#"
import sys,json,socket
port=int(sys.argv[1]);tok=sys.argv[2]
def out(m):
  sys.stdout.write(json.dumps(m)+"\n");sys.stdout.flush()
for line in sys.stdin:
  try: m=json.loads(line)
  except Exception: continue
  if "id" not in m: continue
  i=m["id"];me=m.get("method")
  if me=="initialize": r={"protocolVersion":m.get("params",{}).get("protocolVersion","2025-06-18"),"capabilities":{"tools":{}},"serverInfo":{"name":"kintoun","version":"1"}}
  elif me=="tools/list": r={"tools":[{"name":"approve","description":"Ask the Kumohane AI user whether a tool call may run.","inputSchema":{"type":"object","properties":{"tool_name":{"type":"string"},"input":{"type":"object"}},"required":["tool_name","input"]}}]}
  elif me=="tools/call":
    a=m["params"]["arguments"]
    try:
      s=socket.create_connection(("127.0.0.1",port),10);s.settimeout(None)
      s.sendall((json.dumps({"token":tok,"tool":a.get("tool_name"),"input":a.get("input")})+"\n").encode())
      ans=s.makefile().readline().strip() or json.dumps({"behavior":"deny","message":"no answer"})
    except Exception:
      ans=json.dumps({"behavior":"deny","message":"chat window not reachable"})
    r={"content":[{"type":"text","text":ans}]}
  elif me=="ping": r={}
  else:
    out({"jsonrpc":"2.0","id":i,"error":{"code":-32601,"message":"not found"}});continue
  out({"jsonrpc":"2.0","id":i,"result":r})
"#;

/// 列出遠端對話用的 shell：每個檔案先印 `\x1e路徑\t修改時間`，再印前面一段內容
const LIST_SH: &str = r#"cd ~/.claude/projects 2>/dev/null || exit 0
ls -t */*.jsonl 2>/dev/null | head -n 150 | while IFS= read -r f; do
  t=$(stat -c %Y "$f" 2>/dev/null || stat -f %m "$f" 2>/dev/null)
  printf '\036%s\t%s\n' "$f" "$t"
  head -n 200 "$f" | head -c 300000
  printf '\n'
  tail -c 300000 "$f" | grep '"type":"custom-title"' | tail -n 1
done"#;

impl Ssh {
    fn base(&self) -> Command {
        let mut c = Command::new("ssh");
        c.args([
            "-o",
            "BatchMode=yes",
            "-o",
            "ConnectTimeout=10",
            "-o",
            "ServerAliveInterval=30",
        ]);
        if let Some(j) = self.jump.as_deref().filter(|j| !j.is_empty()) {
            c.args(["-J", j]);
        }
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            c.creation_flags(0x0800_0000);
        }
        c
    }

    /// 在遠端用 login shell 執行（才找得到 ~/.local/bin 裡的 claude）
    fn remote(&self, c: &mut Command, script: &str) {
        c.arg(&self.host)
            .arg("--")
            .arg(format!("bash -lc {}", sq(script)));
    }

    fn output(&self, script: &str) -> Result<String, String> {
        let mut c = self.base();
        self.remote(&mut c, script);
        let o = c.output().map_err(|e| format!("ssh 打不開：{e}"))?;
        if !o.status.success() && o.stdout.is_empty() {
            let err = String::from_utf8_lossy(&o.stderr);
            return Err(err.lines().last().unwrap_or("連不上").trim().to_owned());
        }
        Ok(String::from_utf8_lossy(&o.stdout).into_owned())
    }

    /// 跑一段指令，連結束代碼一起拿回來（看登入狀態用）
    pub fn run(&self, script: &str) -> Result<(i32, String), String> {
        let mut c = self.base();
        self.remote(&mut c, &with_code(script));
        let o = c.output().map_err(|e| format!("ssh 打不開：{e}"))?;
        let out = String::from_utf8_lossy(&o.stdout).into_owned();
        let Some((body, code)) = out.rsplit_once("__EXIT=") else {
            let err = String::from_utf8_lossy(&o.stderr);
            return Err(err.lines().last().unwrap_or("連不上").trim().to_owned());
        };
        Ok((code.trim().parse().unwrap_or(1), body.trim_end().to_owned()))
    }

    /// 在終端機視窗裡打開這台主機跑指令（登入要輸入或貼上東西時用）
    pub fn terminal_line(&self, script: &str) -> String {
        // Windows 的終端機是 cmd：單引號會原封不動傳給 ssh，要用雙引號；主機在新增時已經檢查過沒有空白和特殊符號
        if cfg!(windows) {
            let mut v = vec!["ssh".to_owned(), "-t".into()];
            if let Some(j) = self.jump.as_deref().filter(|j| !j.is_empty()) {
                v.push("-J".into());
                v.push(j.to_owned());
            }
            v.push(self.host.clone());
            v.push("--".into());
            v.push(format!("\"bash -lc {}\"", sq(script)));
            return v.join(" ");
        }
        let mut v = vec!["ssh".to_owned(), "-t".into()];
        if let Some(j) = self.jump.as_deref().filter(|j| !j.is_empty()) {
            v.push("-J".into());
            v.push(sq(j));
        }
        v.push(sq(&self.host));
        v.push("--".into());
        v.push(sq(&format!("bash -lc {}", sq(script))));
        v.join(" ")
    }

    pub fn list(&self) -> Result<Vec<history::Item>, String> {
        Ok(parse_list(&self.output(LIST_SH)?))
    }

    /// 改遠端 Claude Code 那邊的名稱
    pub fn rename(&self, id: &str, title: &str) -> bool {
        let line = sq(&history::name_line(id, title));
        id_ok(id)
            && self
                .run(&format!("for f in ~/.claude/projects/*/{id}.jsonl; do [ -f \"$f\" ] || continue; [ -z \"$(tail -c 1 \"$f\")\" ] || echo >> \"$f\"; printf '%s\\n' {line} >> \"$f\"; done"))
                .is_ok_and(|(code, _)| code == 0)
    }

    pub fn load(&self, id: &str) -> Vec<Value> {
        if !id_ok(id) {
            return vec![];
        }
        self.output(&format!("cat ~/.claude/projects/*/{id}.jsonl 2>/dev/null"))
            .map(|t| history::load_lines(t.lines().map(str::to_owned)))
            .unwrap_or_default()
    }

    /// 在遠端跑 claude 的指令；`gate` 有的話開反向通道，讓遠端能回來問權限
    pub fn command(
        &self,
        cwd: &str,
        resume: Option<&str>,
        opts: &claude::Opts,
        gate: Option<&approve::Gate>,
    ) -> Command {
        let mut opts = opts.clone();
        let mut c = self.base();
        opts.mcp = gate.map(|g| {
            c.args([
                "-o",
                // 遠端那個埠被別的程式占走時要直接失敗：不然通行碼會送到別的程式手上
                "ExitOnForwardFailure=yes",
                "-R",
                &format!("{0}:127.0.0.1:{0}", g.port),
            ]);
            json!({"mcpServers": {"kintoun": {
                "type": "stdio", "command": "python3",
                "args": ["-c", PY_MCP, g.port.to_string(), g.token],
            }}})
            .to_string()
        });
        if opts.mode.as_deref() == Some("bypassPermissions") {
            opts.mcp = None;
        }
        let args: Vec<String> = claude::args(resume, &opts).iter().map(|a| sq(a)).collect();
        let cd = if cwd.is_empty() {
            String::new()
        } else {
            // 找不到資料夾就停下來，不能在別的地方動手改檔案
            format!("cd {} && ", dir(cwd))
        };
        self.remote(&mut c, &format!("{cd}exec claude {}", args.join(" ")));
        c
    }
}

fn parse_list(out: &str) -> Vec<history::Item> {
    out.split('\u{1e}')
        .filter_map(|block| {
            let (head, body) = block.split_once('\n')?;
            let (path, time) = head.split_once('\t')?;
            let id = path.rsplit('/').next()?.strip_suffix(".jsonl")?.to_owned();
            if !id_ok(&id) {
                return None;
            }
            let time = time.trim().parse::<i64>().unwrap_or(0) * 1000;
            history::summarize_lines(id, time, body.lines().map(str::to_owned))
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quotes_for_remote_shell() {
        assert_eq!(sq("a b"), "'a b'");
        assert_eq!(sq("it's"), r"'it'\''s'");
    }

    #[test]
    fn remote_folders_and_exit_codes() {
        assert_eq!(dir("~"), "~");
        assert_eq!(dir("~/my app"), "~/'my app'");
        assert_eq!(dir("~bob/x"), "'~bob/x'");
        assert_eq!(dir("/a b"), "'/a b'");
        #[cfg(unix)]
        for (s, want) in [("true", "0"), ("sh -c 'exit 7'", "7"), ("exit 127\necho no", "127")] {
            let o = Command::new("bash").args(["-c", &with_code(s)]).output().unwrap();
            assert_eq!(String::from_utf8_lossy(&o.stdout).trim().rsplit_once("__EXIT=").unwrap().1, want);
        }
    }

    #[test]
    fn reads_remote_listing() {
        let out = "\u{1e}-home-x/abc-1.jsonl\t1700000000\n{\"type\":\"user\",\"cwd\":\"/home/x\",\"message\":{\"content\":\"你好\"}}\n\n\u{1e}bad/../x.jsonl\t1\n{}\n";
        let v = parse_list(out);
        assert_eq!(v.len(), 1);
        assert_eq!(
            (
                v[0].id.as_str(),
                v[0].title.as_str(),
                v[0].cwd.as_str(),
                v[0].time
            ),
            ("abc-1", "你好", "/home/x", 1_700_000_000_000)
        );
    }
}
