//! AI 工具的帳號：有沒有安裝、有沒有登入，以及打開終端機跑登入、登出、安裝的指令。
//!
//! 做法參考 claudecodeui：狀態用各工具自己的指令查（`claude auth status`、`agy login --status`、
//! `codex login status`），登入則在真正的終端機視窗裡跑工具自己的登入指令，
//! 所以瀏覽器登入、貼授權碼這些步驟都照工具原本的流程走，筋斗雲不碰帳號密碼。
//! SSH 來源一樣：用 `ssh -t` 在那台主機上跑。

use super::remote::{Ssh, sq};
use serde_json::{Value, json};
use std::{
    io::Read,
    process::{Command, Stdio},
    thread,
    time::{Duration, Instant},
};

/// 支援登入的工具
pub const TOOLS: [&str; 4] = ["claude", "agy", "codex", "copilot"];

pub fn name(tool: &str) -> &'static str {
    match tool {
        "claude" => "Claude Code",
        "agy" => "Antigravity",
        "codex" => "Codex",
        "copilot" => "GitHub Copilot",
        _ => "?",
    }
}

/// 跑一個指令拿 (結束代碼, 輸出)；沒裝回傳 127
type Runner<'a> = dyn Fn(&[&str]) -> Result<(i32, String), String> + 'a;

fn local_runner(path: Option<&str>) -> impl Fn(&[&str]) -> Result<(i32, String), String> + '_ {
    move |args: &[&str]| {
        let Some(bin) = super::which(args[0], path) else {
            return Ok((127, String::new()));
        };
        let mut c = Command::new(bin);
        c.args(&args[1..])
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped());
        if let Some(p) = path {
            c.env("PATH", p); // 用 node 寫的工具（codex、copilot）要找得到 node
        }
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            c.creation_flags(0x0800_0000);
        }
        run_timeout(c, Duration::from_secs(25))
    }
}

/// 最多等這麼久；卡住（例如在等人輸入）就砍掉
fn run_timeout(mut c: Command, limit: Duration) -> Result<(i32, String), String> {
    let mut ch = c.spawn().map_err(|e| e.to_string())?;
    let mut so = ch.stdout.take();
    let mut se = ch.stderr.take();
    let a = thread::spawn(move || {
        let mut s = String::new();
        if let Some(o) = so.as_mut() {
            let _ = o.read_to_string(&mut s);
        }
        s
    });
    let b = thread::spawn(move || {
        let mut s = String::new();
        if let Some(o) = se.as_mut() {
            let _ = o.read_to_string(&mut s);
        }
        s
    });
    let start = Instant::now();
    let code = loop {
        if let Some(st) = ch.try_wait().map_err(|e| e.to_string())? {
            break st.code().unwrap_or(1);
        }
        if start.elapsed() > limit {
            let _ = ch.kill();
            let _ = ch.wait();
            return Err("查太久沒有回應".into());
        }
        thread::sleep(Duration::from_millis(100));
    };
    let mut out = a.join().unwrap_or_default();
    let err = b.join().unwrap_or_default();
    if !err.trim().is_empty() {
        out.push('\n');
        out.push_str(&err);
    }
    Ok((code, out))
}

fn remote_runner(ssh: &Ssh) -> impl Fn(&[&str]) -> Result<(i32, String), String> + '_ {
    move |args: &[&str]| {
        let line: Vec<String> = args.iter().map(|a| sq(a)).collect();
        ssh.run(&format!(
            "command -v {} >/dev/null 2>&1 || exit 127\n{} 2>&1",
            sq(args[0]),
            line.join(" ")
        ))
    }
}

fn first_line(s: &str) -> String {
    s.lines()
        .map(str::trim)
        .find(|l| !l.is_empty())
        .unwrap_or("")
        .chars()
        .take(120)
        .collect()
}

fn version(run: &Runner, bin: &str) -> Result<Option<String>, String> {
    let (code, out) = run(&[bin, "--version"])?;
    if code == 127 {
        return Ok(None);
    }
    let l = first_line(&out);
    let v = l.split_whitespace().find(|w| w.chars().next().is_some_and(|c| c.is_ascii_digit())).unwrap_or(&l);
    Ok(Some(v.trim_end_matches(['.', ',']).to_owned()))
}

/// 一個工具在一台電腦上的狀態
pub fn status(tool: &str, ssh: Option<&Ssh>, path: Option<&str>) -> Value {
    let local;
    let remote;
    let run: &Runner = match ssh {
        Some(s) => {
            remote = remote_runner(s);
            &remote
        }
        None => {
            local = local_runner(path);
            &local
        }
    };
    match check(tool, run, ssh.is_none(), path) {
        Ok(v) => v,
        Err(e) => json!({"installed": null, "error": e}),
    }
}

fn check(tool: &str, run: &Runner, local: bool, path: Option<&str>) -> Result<Value, String> {
    let Some(ver) = version(run, tool)? else {
        return Ok(json!({"installed": false}));
    };
    let mut v = json!({"installed": true, "version": ver, "chat": true});
    match tool {
        "claude" => {
            let (code, out) = run(&["claude", "auth", "status", "--json"])?;
            let j: Option<Value> = out.find('{').and_then(|i| serde_json::from_str(&out[i..]).ok());
            match j {
                Some(j) => {
                    v["signedIn"] = json!(j["loggedIn"].as_bool().unwrap_or(false));
                    v["account"] = j["email"].clone();
                    v["how"] = json!(match j["authMethod"].as_str().unwrap_or("") {
                        "claude.ai" => "Claude 訂閱",
                        "console" | "api_key" | "apiKey" => "API 金鑰",
                        "" | "none" => "",
                        m => m,
                    });
                    if let Some(t) = j["subscriptionType"].as_str() {
                        v["plan"] = json!(t);
                    }
                }
                None => v["signedIn"] = json!(code == 0),
            }
        }
        "agy" => {
            let (code, out) = run(&["agy", "login", "--status"])?;
            // 舊版 agy 沒有 login 這個指令：查不出來，請使用者先更新
            if out.contains("unexpected argument") {
                v["signedIn"] = Value::Null;
                v["old"] = json!(true);
                return Ok(v);
            }
            v["signedIn"] = json!(code == 0);
            let l = first_line(&out);
            // 「Signed in as 帳號 (Google OAuth).」
            if let Some(rest) = l.strip_prefix("Signed in as ") {
                let rest = rest.trim_end_matches('.');
                match rest.rsplit_once(" (") {
                    Some((acc, how)) => {
                        v["account"] = json!(acc);
                        v["how"] = json!(how.trim_end_matches(')'));
                    }
                    None => v["account"] = json!(rest),
                }
            }
        }
        "codex" => {
            let (code, out) = run(&["codex", "login", "status"])?;
            let l = first_line(&out);
            let yes = code == 0 && !l.to_lowercase().contains("not logged in");
            v["signedIn"] = json!(yes);
            if yes {
                v["how"] = json!(l.trim_start_matches("Logged in using ").trim_start_matches("Logged in "));
            }
            // 聊天要經過 codex-acp（ACP 轉接器）
            let (c2, _) = run(&["codex-acp", "--help"])?;
            v["chat"] = json!(c2 != 127);
        }
        "copilot" => {
            // Copilot 沒有查狀態的指令：照官方文件的順序看環境變數、存好的登入、GitHub CLI 的登入
            let (signed, how, acc) = if local {
                copilot_local(path)
            } else {
                let (_, out) = run(&[
                    "sh",
                    "-c",
                    "[ -n \"$COPILOT_GITHUB_TOKEN$GH_TOKEN$GITHUB_TOKEN\" ] && echo ENV; \
                     grep -q '\"login\"' ~/.copilot/config.json 2>/dev/null && echo CFG; \
                     command -v gh >/dev/null && gh auth status >/dev/null 2>&1 && echo GH; true",
                ])?;
                copilot_pick(out.contains("ENV"), out.contains("CFG"), out.contains("GH"), None)
            };
            v["signedIn"] = json!(signed);
            v["how"] = json!(how);
            v["account"] = json!(acc);
        }
        _ => {}
    }
    Ok(v)
}

fn copilot_pick(env: bool, saved: bool, gh: bool, acc: Option<String>) -> (bool, &'static str, Option<String>) {
    if env {
        (true, "環境變數裡的權杖", None)
    } else if saved {
        (true, "Copilot 自己的登入", acc)
    } else if gh {
        (true, "沿用 GitHub CLI 的登入", None)
    } else {
        (false, "", None)
    }
}

fn copilot_local(path: Option<&str>) -> (bool, &'static str, Option<String>) {
    let env = ["COPILOT_GITHUB_TOKEN", "GH_TOKEN", "GITHUB_TOKEN"]
        .iter()
        .any(|k| std::env::var(k).is_ok_and(|v| !v.trim().is_empty()));
    let cfg: Option<Value> = dirs::home_dir()
        .and_then(|h| std::fs::read(h.join(".copilot").join("config.json")).ok())
        .and_then(|b| serde_json::from_slice(&b).ok());
    let acc = cfg.as_ref().and_then(|c| {
        c["last_logged_in_user"]["login"]
            .as_str()
            .or_else(|| c["logged_in_users"][0]["login"].as_str())
            .map(str::to_owned)
    });
    let mut saved = acc.is_some();
    if !saved && cfg!(target_os = "macos") {
        saved = Command::new("security")
            .args(["find-generic-password", "-s", "copilot-cli"])
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status()
            .is_ok_and(|s| s.success());
    }
    let run = local_runner(path);
    let gh = !saved && !env && run(&["gh", "auth", "status"]).is_ok_and(|(c, _)| c == 0);
    copilot_pick(env, saved, gh, acc)
}

/// 登入、登出、安裝要跑的指令；None = 這個工具不支援
pub fn command(tool: &str, action: &str, remote: bool) -> Option<String> {
    let win = cfg!(windows) && !remote;
    Some(
        match (tool, action) {
            ("claude", "login") => "claude auth login",
            ("claude", "logout") => "claude auth logout",
            ("claude", "install") if win => {
                "powershell -NoProfile -ExecutionPolicy Bypass -Command \"irm https://claude.ai/install.ps1 | iex\""
            }
            ("claude", "install") => "curl -fsSL https://claude.ai/install.sh | bash",
            ("agy", "login") if remote => "agy login --no-browser",
            ("agy", "login") => "agy login",
            ("agy", "logout") => "agy logout",
            ("agy", "update") => "agy update",
            ("claude", "update") => "claude update",
            ("codex", "login") if remote => "codex login --device-auth",
            ("codex", "login") => "codex login",
            ("codex", "logout") => "codex logout",
            ("codex", "install") => "npm install -g @openai/codex @zed-industries/codex-acp",
            ("copilot", "login") => "copilot login",
            ("copilot", "install") => "npm install -g @github/copilot",
            _ => return None,
        }
        .to_owned(),
    )
}

/// 沒有安裝指令的工具：打開官網
pub fn site(tool: &str) -> Option<&'static str> {
    match tool {
        "agy" => Some("https://antigravity.google/"),
        _ => None,
    }
}

/// 打開終端機視窗跑指令。`title` 會先印出來，跑完停在那裡等使用者看結果再關。
/// 回傳一個檔案路徑：指令跑完時會把結束代碼寫進去，用 [`wait_done`] 等。
pub fn open_terminal(title: &str, line: &str, path: Option<&str>) -> Result<std::path::PathBuf, String> {
    let dir = crate::config::dir().join("run");
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let stamp = super::store::now();
    let done = dir.join(format!("kintoun-{stamp:x}.done"));
    let _ = std::fs::remove_file(&done);
    if cfg!(windows) {
        // 標題會直接寫進批次檔：拿掉 cmd 的特殊符號，不然 & 之類會變成另一個指令
        let title: String = title.chars().filter(|c| !"&|<>^%\"\r\n".contains(*c)).collect();
        let f = dir.join(format!("kintoun-{stamp:x}.cmd"));
        let body = format!(
            "@echo off\r\nchcp 65001 >nul\r\ntitle {title}\r\necho {title}\r\necho.\r\ncall {line}\r\n>\"{d}\" echo %errorlevel%\r\necho.\r\necho 跑完了，可以關掉這個視窗。\r\npause >nul\r\ndel \"%~f0\" >nul 2>&1\r\n",
            d = done.display()
        );
        std::fs::write(&f, body).map_err(|e| e.to_string())?;
        let mut c = Command::new("cmd");
        c.args(["/c", "start", ""]).arg(&f);
        c.spawn().map_err(|e| e.to_string())?;
    } else {
        let f = dir.join(format!("kintoun-{stamp:x}.command"));
        let path_line = path.map(|p| format!("export PATH={}\n", sq(p))).unwrap_or_default();
        let body = format!(
            "#!/bin/zsh\n{path_line}clear\nprintf '%s\\n\\n' {t}\n{line}\necho $? > {d}\necho\necho '跑完了，可以關掉這個視窗。'\nrm -f \"$0\"\n",
            t = sq(title),
            d = sq(&done.to_string_lossy())
        );
        std::fs::write(&f, body).map_err(|e| e.to_string())?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            let _ = std::fs::set_permissions(&f, std::fs::Permissions::from_mode(0o755));
        }
        let mut c = Command::new("open");
        if cfg!(target_os = "macos") {
            c.arg("-a").arg("Terminal");
        }
        c.arg(&f).spawn().map_err(|e| e.to_string())?;
    }
    Ok(done)
}

/// 等終端機裡的指令跑完（最多 `limit`）；回傳結束代碼，等不到回傳 None
pub fn wait_done(done: &std::path::Path, limit: Duration) -> Option<i32> {
    let start = Instant::now();
    while start.elapsed() < limit {
        if let Ok(t) = std::fs::read_to_string(done)
            && !t.trim().is_empty()
        {
            let _ = std::fs::remove_file(done);
            return Some(t.trim().parse().unwrap_or(1));
        }
        thread::sleep(Duration::from_millis(500));
    }
    None
}

/// 不用互動的動作（登出）直接在背景跑
pub fn run_quiet(line: &str, ssh: Option<&Ssh>, path: Option<&str>) -> Result<(), String> {
    let (code, out) = match ssh {
        Some(s) => s.run(&format!("{line} 2>&1"))?,
        None => {
            let parts: Vec<&str> = line.split_whitespace().collect();
            local_runner(path)(&parts)?
        }
    };
    if code == 0 {
        Ok(())
    } else {
        Err(first_line(&out))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn commands_per_tool() {
        assert_eq!(command("claude", "login", false).as_deref(), Some("claude auth login"));
        assert_eq!(command("codex", "login", true).as_deref(), Some("codex login --device-auth"));
        assert_eq!(command("agy", "login", true).as_deref(), Some("agy login --no-browser"));
        assert!(command("agy", "install", false).is_none());
        assert!(command("copilot", "logout", false).is_none());
        assert!(command("nope", "login", false).is_none());
    }

    #[test]
    fn copilot_order() {
        assert_eq!(copilot_pick(true, true, true, None).1, "環境變數裡的權杖");
        assert_eq!(copilot_pick(false, true, true, Some("me".into())).2.as_deref(), Some("me"));
        assert!(!copilot_pick(false, false, false, None).0);
    }

    #[test]
    fn reads_versions() {
        let run = |a: &[&str]| -> Result<(i32, String), String> {
            Ok(match a[0] {
                "claude" => (0, "2.1.358 (Claude Code)\n".into()),
                "codex" => (0, "codex-cli 0.80.0".into()),
                _ => (127, String::new()),
            })
        };
        assert_eq!(version(&run, "claude").unwrap().as_deref(), Some("2.1.358"));
        assert_eq!(version(&run, "codex").unwrap().as_deref(), Some("0.80.0"));
        assert_eq!(version(&run, "agy").unwrap(), None);
    }
}
