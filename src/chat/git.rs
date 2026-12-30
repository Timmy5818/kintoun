//! Git 面板：看改了什麼、勾選要提交的檔案、提交、切分支、拉取／推送。
//! 用使用者電腦上的 `git`，在目前對話的資料夾裡執行；網路相關的動作在背景跑。

use serde_json::{Value, json};
use std::{path::Path, process::Command};

fn run(cwd: &Path, args: &[&str]) -> Result<String, String> {
    let mut c = Command::new("git");
    c.arg("-C")
        .arg(cwd)
        .args(args)
        .env("GIT_TERMINAL_PROMPT", "0");
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        c.creation_flags(0x0800_0000);
    }
    let o = c.output().map_err(|e| format!("找不到 git：{e}"))?;
    if o.status.success() {
        Ok(String::from_utf8_lossy(&o.stdout).into_owned())
    } else {
        let e = String::from_utf8_lossy(&o.stderr);
        Err(e.trim().lines().last().unwrap_or("git 失敗").to_owned())
    }
}

/// 只接受 git status 列出來的相對路徑（不能跳出資料夾）
fn path_ok(p: &str) -> bool {
    !p.is_empty()
        && !p.starts_with('/')
        && !p.starts_with('-')
        && !p.split(['/', '\\']).any(|x| x == "..")
}

fn branch_ok(b: &str) -> bool {
    !b.is_empty()
        && !b.starts_with('-')
        && !b.contains("..")
        && !b
            .chars()
            .any(|c| c.is_whitespace() || "~^:?*[\\".contains(c))
}

/// `git status --porcelain=v1 -b` → {branch, ahead, behind, files:[{path, x, y}]}
pub fn parse_status(out: &str) -> Value {
    let mut branch = String::new();
    let (mut ahead, mut behind) = (0, 0);
    let mut files = vec![];
    for l in out.lines() {
        if let Some(h) = l.strip_prefix("## ") {
            let h = h.trim_start_matches("No commits yet on ");
            let (name, rest) = h
                .split_once("...")
                .unwrap_or((h.split(' ').next().unwrap_or(h), h));
            branch = name.to_owned();
            let num = |k: &str| {
                rest.split(k)
                    .nth(1)
                    .and_then(|s| {
                        s.split(|c: char| !c.is_ascii_digit())
                            .next()?
                            .parse::<u32>()
                            .ok()
                    })
                    .unwrap_or(0)
            };
            ahead = num("ahead ");
            behind = num("behind ");
        } else if l.len() > 3 {
            let (Some(x), Some(y), Some(p)) = (l.get(0..1), l.get(1..2), l.get(3..)) else { continue };
            let p = p.split(" -> ").last().unwrap_or(p).trim_matches('"');
            files.push(json!({"path": p, "x": x, "y": y}));
        }
    }
    json!({"branch": branch, "ahead": ahead, "behind": behind, "files": files})
}

/// 一個 Git 動作；回傳給畫面的結果
pub fn act(cwd: &Path, action: &str, path: &str, arg: &str) -> Value {
    let r = (|| -> Result<Value, String> {
        if run(cwd, &["rev-parse", "--is-inside-work-tree"]).is_err() {
            return Err("這個資料夾不是 Git 專案".into());
        }
        match action {
            "status" => {}
            "diff" if path_ok(path) => {
                let mut d = run(cwd, &["diff", "--cached", "--", path])?;
                d.push_str(&run(cwd, &["diff", "--", path])?);
                if d.trim().is_empty() {
                    // 新檔案：直接顯示內容
                    let full = cwd.join(path);
                    let t = std::fs::read(&full)
                        .map(|b| String::from_utf8_lossy(&b[..b.len().min(60_000)]).into_owned())
                        .unwrap_or_default();
                    d = t.lines().map(|l| format!("+{l}\n")).collect();
                }
                return Ok(json!({"diff": d, "path": path}));
            }
            "stage" if path_ok(path) => {
                run(cwd, &["add", "--", path])?;
            }
            "unstage" if path_ok(path) => {
                run(cwd, &["restore", "--staged", "--", path])?;
            }
            "stageAll" => {
                run(cwd, &["add", "-A"])?;
            }
            "commit" if !arg.trim().is_empty() => {
                run(cwd, &["commit", "-m", arg])?;
            }
            "branches" => {
                let b = run(cwd, &["branch", "--format=%(refname:short)"])?;
                return Ok(json!({"branches": b.lines().collect::<Vec<_>>()}));
            }
            "checkout" if branch_ok(arg) => {
                run(cwd, &["switch", arg])?;
            }
            "newBranch" if branch_ok(arg) => {
                run(cwd, &["switch", "-c", arg])?;
            }
            "pull" => {
                run(cwd, &["pull", "--ff-only"])?;
            }
            "push" => {
                run(cwd, &["push"])?;
            }
            _ => return Err("不支援的動作".into()),
        }
        // 中文等非英文檔名不要被轉成 \347\255\206 這種八進位，後面的加入、差異才找得到檔案
        let mut s = parse_status(&run(cwd, &["-c", "core.quotePath=false", "status", "--porcelain=v1", "-b", "-uall"])?);
        s["log"] = json!(
            run(cwd, &["log", "-5", "--format=%h %s"])
                .unwrap_or_default()
                .lines()
                .collect::<Vec<_>>()
        );
        Ok(s)
    })();
    match r {
        Ok(mut v) => {
            v["action"] = json!(action);
            v
        }
        Err(e) => json!({"action": action, "error": e}),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_git_status() {
        let v = parse_status(
            "## main...origin/main [ahead 2, behind 1]\nM  src/a.rs\n M b.txt\n?? new.txt\nR  old -> new2\n",
        );
        assert_eq!(v["branch"], "main");
        assert_eq!(
            (v["ahead"].as_u64(), v["behind"].as_u64()),
            (Some(2), Some(1))
        );
        assert_eq!(v["files"].as_array().unwrap().len(), 4);
        assert_eq!(v["files"][0]["x"], "M");
        assert_eq!(v["files"][1]["y"], "M");
        assert_eq!(v["files"][3]["path"], "new2");
        assert_eq!(parse_status("中文\n?? 中文.txt\n")["files"][0]["path"], "中文.txt"); // 看不懂的行跳過，不能當掉
        assert_eq!(
            parse_status("## No commits yet on main\n")["branch"],
            "main"
        );
        assert!(path_ok("src/a.rs") && !path_ok("../x") && !path_ok("/etc") && !path_ok("-rf"));
        assert!(branch_ok("feat/x") && !branch_ok("-d") && !branch_ok("a b"));
    }
}
