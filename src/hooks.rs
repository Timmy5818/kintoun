//! 把「通知人物」的指令裝進各個 AI 工具的設定檔。
//! 規則：只增減自己的項目；讀不懂就不動；寫入前備份；移除後跟原本一樣。

use crate::config::Tools;
use serde_json::{Map, Value, json};
use std::{
    fs, io,
    path::{Path, PathBuf},
};

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Tool {
    Claude,
    Codex,
    Copilot,
    Antigravity,
}

type Events = &'static [(&'static str, &'static str, Option<&'static str>)];

impl Tool {
    pub const ALL: [Tool; 4] = [Tool::Claude, Tool::Codex, Tool::Copilot, Tool::Antigravity];

    pub fn key(self) -> &'static str {
        match self {
            Tool::Claude => "claude",
            Tool::Codex => "codex",
            Tool::Copilot => "copilot",
            Tool::Antigravity => "antigravity",
        }
    }

    pub fn on(self, t: &Tools) -> bool {
        match self {
            Tool::Claude => t.claude,
            Tool::Codex => false, // 不再支援；留著是為了把以前加進去的通知移除
            Tool::Copilot => t.copilot,
            Tool::Antigravity => t.antigravity,
        }
    }

    /// 工具自己的資料夾；存在就代表這台電腦有裝過
    pub fn home(self, home: &Path) -> PathBuf {
        let env = |k: &str, d: &str| {
            std::env::var_os(k)
                .filter(|v| !v.is_empty())
                .map_or_else(|| home.join(d), PathBuf::from)
        };
        match self {
            Tool::Claude => home.join(".claude"),
            Tool::Codex => env("CODEX_HOME", ".codex"),
            Tool::Copilot => env("COPILOT_HOME", ".copilot"),
            Tool::Antigravity => home.join(".gemini"),
        }
    }

    pub fn found(self) -> bool {
        dirs::home_dir().is_some_and(|h| {
            let d = self.home(&h);
            match self {
                // ~/.gemini 也可能是 Gemini CLI 留下的
                Tool::Antigravity => [
                    "antigravity",
                    "antigravity-cli",
                    "antigravity-ide",
                    "config",
                ]
                .iter()
                .any(|x| d.join(x).is_dir()),
                _ => d.is_dir(),
            }
        })
    }

    fn file(self, home: &Path) -> PathBuf {
        let d = self.home(home);
        match self {
            Tool::Claude => d.join("settings.json"),
            Tool::Codex => d.join("hooks.json"),
            Tool::Copilot => d.join("hooks").join("kintoun.json"),
            Tool::Antigravity => d.join("config").join("hooks.json"),
        }
    }

    /// （事件, 狀態, 篩選）
    fn events(self) -> Events {
        const ASK: Option<&str> = Some("permission_prompt|elicitation_dialog");
        match self {
            Tool::Claude => &[
                ("UserPromptSubmit", "think", None),
                ("PreToolUse", "tool", None),
                ("PostToolUse", "think", None),
                ("Notification", "ask", ASK),
                ("Stop", "done", None),
                ("SessionEnd", "end", None),
            ],
            Tool::Codex => &[
                ("UserPromptSubmit", "think", None),
                ("PreToolUse", "tool", None),
                ("PostToolUse", "think", None),
                ("PermissionRequest", "ask", None),
                ("Stop", "done", None),
                ("Interrupt", "end", None),
                ("SessionEnd", "end", None),
            ],
            // 不要用 preToolUse：Copilot 在指令失敗時會「拒絕使用工具」，
            // 哪天程式被刪掉，Copilot 就什麼都不能做了
            Tool::Copilot => &[
                ("userPromptSubmitted", "think", None),
                ("postToolUse", "think", None),
                ("notification", "ask", ASK),
                ("agentStop", "done", None),
                ("sessionEnd", "end", None),
            ],
            Tool::Antigravity => &[
                ("PreInvocation", "think", None),
                ("PreToolUse", "tool", Some("*")),
                ("Stop", "done", None),
            ],
        }
    }
}

/// 1.0 版裝的通知長這樣；現在的是 `--state … --from …`
const OLD_MARK: &str = " --claude-state ";

fn is_ours(v: &Value) -> bool {
    let cmd = |h: &Value| {
        h["command"].as_str().is_some_and(|c| {
            c.contains(OLD_MARK) || (c.contains(" --state ") && c.contains(" --from "))
        })
    };
    cmd(v) || v["hooks"].as_array().is_some_and(|hs| hs.iter().any(cmd))
}

fn command(tool: Tool, exe: &str, word: &str) -> String {
    format!("\"{exe}\" --state {word} --from {}", tool.key())
}

/// Claude Code 與 Codex 的格式相同
fn apply_nested(cfg: &mut Value, tool: Tool, exe: Option<&str>) -> Result<(), &'static str> {
    let root = cfg.as_object_mut().ok_or("設定檔格式不對")?;
    let hooks = root
        .entry("hooks")
        .or_insert_with(|| Value::Object(Map::new()))
        .as_object_mut()
        .ok_or("hooks 格式不對")?;
    if hooks.values().any(|l| !l.is_array()) {
        return Err("hooks 格式不對");
    }
    for list in hooks.values_mut() {
        list.as_array_mut()
            .expect("上面檢查過")
            .retain(|e| !is_ours(e));
    }
    if let Some(exe) = exe {
        for (event, word, matcher) in tool.events() {
            let mut e =
                json!({"hooks": [{"type": "command", "command": command(tool, exe, word)}]});
            if let Some(m) = matcher {
                e["matcher"] = json!(m);
            }
            let list = hooks.entry(*event).or_insert_with(|| json!([]));
            list.as_array_mut().expect("上面檢查過").push(e);
        }
    }
    hooks.retain(|_, l| !l.as_array().is_some_and(Vec::is_empty));
    if hooks.is_empty() {
        root.shift_remove("hooks");
    }
    Ok(())
}

/// Antigravity：最外層是「名字 → 設定」，我們只佔用自己的名字
fn apply_antigravity(cfg: &mut Value, exe: Option<&str>) -> Result<(), &'static str> {
    const NAME: &str = "kintoun";
    let root = cfg.as_object_mut().ok_or("設定檔格式不對")?;
    root.shift_remove(NAME);
    let Some(exe) = exe else { return Ok(()) };
    let mut mine = Map::new();
    for (event, word, matcher) in Tool::Antigravity.events() {
        let h = json!({"type": "command", "command": command(Tool::Antigravity, exe, word), "timeout": 5});
        let v = matcher.map_or_else(|| h.clone(), |m| json!({"matcher": m, "hooks": [h]}));
        mine.insert((*event).into(), json!([v]));
    }
    root.insert(NAME.into(), Value::Object(mine));
    Ok(())
}

/// Copilot：整個檔案都是我們的
fn copilot_file(exe: &str) -> Value {
    let mut hooks = Map::new();
    for (event, word, matcher) in Tool::Copilot.events() {
        let mut h = json!({
            "type": "command",
            "exec": exe,
            "args": ["--state", word, "--from", "copilot"],
            "timeoutSec": 5
        });
        if let Some(m) = matcher {
            h["matcher"] = json!(m);
        }
        hooks.insert((*event).into(), json!([h]));
    }
    json!({"version": 1, "hooks": hooks})
}

fn read(p: &Path) -> io::Result<Value> {
    match fs::read(p) {
        Ok(b) if b.iter().all(u8::is_ascii_whitespace) => Ok(json!({})),
        // 看不懂就停手，絕對不能拿空白設定蓋掉使用者的檔案
        Ok(b) => serde_json::from_slice(&b).map_err(io::Error::other),
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(json!({})),
        Err(e) => Err(e),
    }
}

fn write(p: &Path, v: &Value) -> io::Result<()> {
    if let Some(d) = p.parent() {
        fs::create_dir_all(d)?;
    }
    // 設定檔可能是連結（有人用同步工具管理），要寫到真正的檔案，不要把連結換掉
    let p = fs::canonicalize(p).unwrap_or_else(|_| p.to_owned());
    if p.exists() {
        fs::copy(&p, p.with_extension("json.kintoun-backup"))?;
    }
    let tmp = p.with_extension("json.kintoun-tmp");
    fs::write(&tmp, serde_json::to_vec_pretty(v)?)?;
    fs::rename(tmp, p)
}

fn set_in(home: &Path, tool: Tool, exe: Option<&str>) -> io::Result<()> {
    let p = tool.file(home);
    if tool == Tool::Copilot {
        return match exe {
            Some(exe) if read(&p).ok().as_ref() == Some(&copilot_file(exe)) => Ok(()),
            Some(exe) => write(&p, &copilot_file(exe)),
            None if p.exists() => fs::remove_file(p),
            None => Ok(()),
        };
    }
    if exe.is_none() && !p.exists() {
        return Ok(());
    }
    let before = read(&p)?;
    let mut after = before.clone();
    match tool {
        Tool::Antigravity => apply_antigravity(&mut after, exe),
        _ => apply_nested(&mut after, tool, exe),
    }
    .map_err(io::Error::other)?;
    // 沒有變化就不要碰檔案；Codex 的設定一變就要使用者重新信任
    if after == before {
        Ok(())
    } else {
        write(&p, &after)
    }
}

fn exe_path() -> io::Result<String> {
    // Windows 的反斜線在 Git Bash 裡會被吃掉
    Ok(std::env::current_exe()?
        .to_string_lossy()
        .replace('\\', "/"))
}

/// 讓四個工具的設定檔符合目前的勾選；回傳失敗的工具與原因
pub fn sync(ai_on: bool, tools: &Tools) -> Vec<(Tool, String)> {
    let (Some(home), Ok(exe)) = (dirs::home_dir(), exe_path()) else {
        return vec![(Tool::Claude, "找不到家目錄".into())];
    };
    Tool::ALL
        .into_iter()
        .filter_map(|t| {
            let on = ai_on && t.on(tools);
            set_in(&home, t, on.then_some(exe.as_str()))
                .err()
                .map(|e| (t, e.to_string()))
        })
        .collect()
}

/// 1.0 版裝過 Claude Code 連動嗎
pub fn had_claude() -> bool {
    dirs::home_dir().is_some_and(|h| {
        read(&Tool::Claude.file(&h)).is_ok_and(|c| {
            c["hooks"].as_object().is_some_and(|o| {
                o.values()
                    .filter_map(Value::as_array)
                    .flatten()
                    .any(is_ours)
            })
        })
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    const EXE: &str = "/Apps/kintoun";

    fn temp(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("goku-hooks-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        d
    }

    #[test]
    fn install_twice_then_remove_restores_everything() {
        let before = json!({
            "model": "opus",
            "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "say done"}]}]},
            "theme": "dark"
        });
        for tool in [Tool::Claude, Tool::Codex, Tool::Antigravity] {
            let home = temp(tool.key());
            let f = tool.file(&home);
            fs::create_dir_all(f.parent().unwrap()).unwrap();
            fs::write(&f, before.to_string()).unwrap();
            set_in(&home, tool, Some(EXE)).unwrap();
            let once = fs::read(&f).unwrap();
            set_in(&home, tool, Some(EXE)).unwrap();
            assert_eq!(once, fs::read(&f).unwrap(), "{tool:?} 重複安裝不該有變化");
            assert!(String::from_utf8(once).unwrap().contains("say done"));
            set_in(&home, tool, None).unwrap();
            assert_eq!(
                read(&f).unwrap().to_string(),
                before.to_string(),
                "{tool:?}"
            );
            fs::remove_dir_all(home).unwrap();
        }
    }

    #[test]
    fn replaces_version_1_hooks() {
        let mut c = json!({"hooks": {"PreToolUse": [{"hooks": [{"type": "command",
            "command": "\"/Apps/kintoun\" --claude-state working"}]}]}});
        apply_nested(&mut c, Tool::Claude, Some(EXE)).unwrap();
        assert!(!c.to_string().contains("--claude-state"));
        assert_eq!(c["hooks"]["PreToolUse"].as_array().unwrap().len(), 1);
    }

    #[test]
    fn copilot_never_gates_tools() {
        let home = temp("copilot");
        set_in(&home, Tool::Copilot, Some(EXE)).unwrap();
        let v = read(&Tool::Copilot.file(&home)).unwrap();
        assert!(v["hooks"].get("preToolUse").is_none() && v["hooks"].get("PreToolUse").is_none());
        set_in(&home, Tool::Copilot, None).unwrap();
        assert!(!Tool::Copilot.file(&home).exists());
        fs::remove_dir_all(home).unwrap();
    }

    #[test]
    fn refuses_files_it_cannot_read() {
        let home = temp("broken");
        let f = Tool::Claude.file(&home);
        fs::create_dir_all(f.parent().unwrap()).unwrap();
        for text in [
            "{ // 註解\n}",
            "[]",
            r#"{"hooks":[]}"#,
            r#"{"hooks":{"Stop":{}}}"#,
        ] {
            fs::write(&f, text).unwrap();
            assert!(set_in(&home, Tool::Claude, Some(EXE)).is_err(), "{text}");
            assert_eq!(fs::read_to_string(&f).unwrap(), text);
        }
        fs::remove_dir_all(home).unwrap();
    }
}
