//! AI 正在做什麼。每個「來源＋對話」各有一個小檔案，互相不會蓋掉。
//! 通知程式只寫一個單字，不碰對話內容。

use crate::config::{self, Config, is_key};
use std::{
    collections::HashSet,
    fs,
    hash::{DefaultHasher, Hash, Hasher},
    io::Read,
    path::PathBuf,
    sync::mpsc,
    thread,
    time::{Duration, SystemTime},
};

#[derive(Clone, Copy, PartialEq, Eq, Debug, PartialOrd, Ord)]
pub enum Act {
    Done,
    Think,
    Tool,
    Ask,
}

impl Act {
    fn word(self) -> &'static str {
        match self {
            Act::Done => "done",
            Act::Think => "think",
            Act::Tool => "tool",
            Act::Ask => "ask",
        }
    }
    fn parse(s: &str) -> Option<Act> {
        Some(match s {
            "done" | "happy" => Act::Done,
            "think" | "working" => Act::Think,
            "tool" => Act::Tool,
            "ask" | "waiting" => Act::Ask,
            _ => return None,
        })
    }
    /// 超過這麼久沒更新就不算數（例如工作被強制中斷，沒有收到結束通知）
    fn stale(self) -> Duration {
        Duration::from_secs(60 * if self == Act::Ask { 60 } else { 10 })
    }
}

fn dir() -> PathBuf {
    config::dir().join("sessions")
}

/// 從通知內容找出對話編號；只取編號，其他欄位不看也不存
fn session_id(json: &str) -> Option<String> {
    let v: serde_json::Value = serde_json::from_str(json).ok()?;
    [
        "session_id",
        "sessionId",
        "rootConversationId",
        "conversationId",
    ]
    .iter()
    .find_map(|k| v.get(k)?.as_str().map(str::to_owned))
}

/// AI 工具會把通知內容從標準輸入送進來；沒有送的話最多等一下就放棄
fn read_stdin() -> Option<String> {
    let (tx, rx) = mpsc::channel();
    thread::spawn(move || {
        let mut s = String::new();
        let _ = std::io::stdin().take(8 << 20).read_to_string(&mut s);
        let _ = tx.send(s);
    });
    rx.recv_timeout(Duration::from_millis(400)).ok()
}

/// 命令列：`--state <狀態> --from <來源>`。任何問題都安靜結束，絕對不能卡住 AI 工具
pub fn report(word: &str, from: &str) {
    // Antigravity 需要 JSON 回應；空物件代表「照你原本的權限規則處理」
    if from == "antigravity" {
        println!("{{}}");
    }
    if !is_key(from) {
        return;
    }
    let known = ["claude", "codex", "copilot", "antigravity"].contains(&from);
    let id = known
        .then(read_stdin)
        .flatten()
        .and_then(|s| session_id(&s))
        .unwrap_or_default();
    let mut h = DefaultHasher::new();
    id.hash(&mut h);
    let file = dir().join(format!("{from}.{:016x}", h.finish()));
    if word == "end" {
        let _ = fs::remove_file(file);
    } else if let Some(a) = Act::parse(word) {
        let _ = fs::create_dir_all(dir()).and_then(|()| fs::write(file, a.word()));
    }
}

#[derive(Clone, PartialEq, Debug, Default)]
pub struct Summary {
    /// 最需要注意的動作；None = 沒有任何 AI 在跑
    pub act: Option<Act>,
    /// 最近一次做完是多久以前
    pub done_ago: Option<Duration>,
    /// 最近一次有動靜是多久以前
    pub last_ago: Option<Duration>,
    /// 正在工作的來源
    pub busy: HashSet<String>,
}

/// 這個來源有沒有打開
fn enabled(c: &Config, from: &str) -> bool {
    match from {
        "claude" => c.tools.claude,
        "codex" => c.tools.codex,
        "copilot" => c.tools.copilot,
        "antigravity" => c.tools.antigravity,
        _ => match from.strip_prefix("chat-") {
            Some(id) => !c.chat_sources_off.iter().any(|x| x == id),
            None => c
                .custom
                .iter()
                .any(|x| x.on && from == format!("custom-{}", x.id)),
        },
    }
}

pub fn summary(c: &Config) -> Summary {
    let mut s = Summary::default();
    if !c.ai_on {
        return s;
    }
    let Ok(list) = fs::read_dir(dir()) else {
        return s;
    };
    let now = SystemTime::now();
    for f in list.flatten() {
        let name = f.file_name().to_string_lossy().into_owned();
        let Some((from, _)) = name.split_once('.') else {
            continue;
        };
        let Ok(t) = f.metadata().and_then(|m| m.modified()) else {
            continue;
        };
        // 時鐘往回調時會失敗，當作剛更新
        let ago = now.duration_since(t).unwrap_or_default();
        if ago > Duration::from_secs(24 * 3600) {
            let _ = fs::remove_file(f.path());
            continue;
        }
        if !enabled(c, from) {
            continue;
        }
        let Some(a) = fs::read_to_string(f.path())
            .ok()
            .and_then(|w| Act::parse(w.trim()))
        else {
            continue;
        };
        s.last_ago = Some(s.last_ago.map_or(ago, |x| x.min(ago)));
        if a == Act::Done {
            s.done_ago = Some(s.done_ago.map_or(ago, |x| x.min(ago)));
        } else if ago < a.stale() {
            s.act = s.act.max(Some(a));
            s.busy.insert(from.to_owned());
        }
    }
    s
}

/// 給 API 轉接用：直接寫入，不經過命令列
pub fn set(from: &str, act: Act) {
    let _ = fs::create_dir_all(dir())
        .and_then(|()| fs::write(dir().join(format!("{from}.relay")), act.word()));
}

/// 給聊天視窗用：每個視窗各寫各的檔案（同時開好幾個也不會互相蓋掉）；None = 拿掉
pub fn set_chat(source: &str, act: Option<Act>) {
    let file = dir().join(format!("chat-{source}.{}", std::process::id()));
    let _ = match act {
        Some(a) => fs::create_dir_all(dir()).and_then(|()| fs::write(file, a.word())),
        None => fs::remove_file(file),
    };
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn chat_sources_can_be_turned_off() {
        let mut c = Config::default();
        assert!(enabled(&c, "chat-ssh-1a"));
        c.chat_sources_off.push("ssh-1a".into());
        assert!(!enabled(&c, "chat-ssh-1a") && enabled(&c, "chat-api-2b"));
        assert!(!enabled(&c, "custom-1"));
    }

    #[test]
    fn finds_session_id_of_every_tool() {
        assert_eq!(
            session_id(r#"{"session_id":"a","x":1}"#).as_deref(),
            Some("a")
        );
        assert_eq!(session_id(r#"{"sessionId":"b"}"#).as_deref(), Some("b"));
        assert_eq!(
            session_id(r#"{"conversationId":"c","rootConversationId":"r"}"#).as_deref(),
            Some("r")
        );
        assert_eq!(session_id("not json"), None);
    }

    #[test]
    fn ask_wins_over_work() {
        assert!(Act::Ask > Act::Tool && Act::Tool > Act::Think && Some(Act::Done) > None);
        assert_eq!(Act::parse("working"), Some(Act::Think)); // 1.0 的指令要繼續能用
    }
}
