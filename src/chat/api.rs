//! 自訂 AI 網址：OpenAI 相容的 `/chat/completions`（串流）。沒有工具，只聊天。
//! 金鑰存在系統的鑰匙圈（macOS）／認證管理員（Windows），不寫進設定檔。

use super::claude::Ev;
use serde_json::{Value, json};
use std::{
    io::{BufRead, BufReader},
    sync::{
        Arc,
        atomic::{AtomicBool, Ordering},
    },
    thread,
    time::Duration,
};

const SERVICE: &str = "Kintoun";

pub fn key(source: &str) -> Option<String> {
    keyring::Entry::new(SERVICE, source)
        .ok()?
        .get_password()
        .ok()
}

pub fn set_key(source: &str, key: &str) -> Result<(), String> {
    let e = keyring::Entry::new(SERVICE, source).map_err(|e| e.to_string())?;
    if key.is_empty() {
        let _ = e.delete_credential();
        Ok(())
    } else {
        e.set_password(key).map_err(|e| e.to_string())
    }
}

/// 只接受 http(s)，而且 http 只限本機（金鑰不能用明碼送到網路上）
pub fn url_ok(url: &str) -> bool {
    let u = url.trim();
    if let Some(rest) = u.strip_prefix("https://") {
        return !rest.is_empty();
    }
    // http 只能連這台電腦：主機要剛好是 localhost／127.0.0.1／[::1]，而且不能有「帳號@」
    let Some(rest) = u.strip_prefix("http://") else { return false };
    let auth = rest.split(['/', '?', '#']).next().unwrap_or("");
    if auth.contains('@') {
        return false;
    }
    let host = if auth.starts_with('[') {
        auth.split(']').next().map(|h| format!("{h}]")).unwrap_or_default()
    } else {
        auth.split(':').next().unwrap_or("").to_string()
    };
    matches!(host.as_str(), "localhost" | "127.0.0.1" | "[::1]")
}

fn endpoint(url: &str) -> String {
    let u = url.trim().trim_end_matches('/');
    if u.ends_with("/chat/completions") {
        u.to_owned()
    } else {
        format!("{u}/chat/completions")
    }
}

/// 我們存的對話 → OpenAI 的 messages。以前的圖片只送有回答過的：AI 不收的圖不能一直卡在對話裡
pub fn messages(history: &[Value], text: &str, images: &[Value]) -> Vec<Value> {
    let mut out: Vec<Value> = history
        .iter()
        .enumerate()
        .filter_map(|(i, m)| {
            let role = m["role"].as_str()?;
            let t: Vec<&str> = m["parts"]
                .as_array()?
                .iter()
                .filter(|p| p["type"] == "text")
                .filter_map(|p| p["text"].as_str())
                .collect();
            let answered = history.get(i + 1).is_some_and(|n| n["role"] == "assistant");
            let pics: Vec<Value> = m["parts"].as_array()?.iter().filter(|p| answered && p["type"] == "image").cloned().collect();
            (!t.is_empty()).then(|| json!({"role": role, "content": content(&t.join("\n\n"), &pics)}))
        })
        .collect();
    out.push(json!({"role": "user", "content": content(text, images)}));
    out
}

/// 只有文字就是一個字串；有圖片就排在文字前面
fn content(text: &str, images: &[Value]) -> Value {
    if images.is_empty() {
        return json!(text);
    }
    let mut c: Vec<Value> = images
        .iter()
        .map(|b| {
            let s = &b["source"];
            json!({"type": "image_url", "image_url": {"url": format!("data:{};base64,{}", s["media_type"].as_str().unwrap_or("image/png"), s["data"].as_str().unwrap_or(""))}})
        })
        .collect();
    c.push(json!({"type": "text", "text": text}));
    json!(c)
}

/// 串流裡的一行 `data: {...}`；回傳這段新的文字
pub fn sse_text(line: &str) -> Option<String> {
    let d = line.strip_prefix("data:")?.trim();
    if d == "[DONE]" {
        return None;
    }
    let v: Value = serde_json::from_str(d).ok()?;
    v["choices"][0]["delta"]["content"]
        .as_str()
        .map(str::to_owned)
}

/// 正在跑的一次請求；丟掉就停止
pub struct Call {
    stop: Arc<AtomicBool>,
}

impl Drop for Call {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::Relaxed);
    }
}

pub fn start(
    url: &str,
    model: &str,
    key: Option<String>,
    messages: Vec<Value>,
    got: impl Fn(Ev) + Send + 'static,
) -> Call {
    let stop = Arc::new(AtomicBool::new(false));
    let s = stop.clone();
    let (url, model) = (endpoint(url), model.to_owned());
    thread::spawn(move || {
        let agent: ureq::Agent = ureq::Agent::config_builder()
            .http_status_as_error(false)
            .max_redirects(0) // 跟著轉址可能把金鑰送到別的網站
            .timeout_connect(Some(Duration::from_secs(20)))
            .tls_config(
                ureq::tls::TlsConfig::builder()
                    .provider(ureq::tls::TlsProvider::NativeTls)
                    .build(),
            )
            .build()
            .into();
        let mut req = agent.post(&url).header("Content-Type", "application/json");
        if let Some(k) = key.as_deref().filter(|k| !k.is_empty()) {
            req = req.header("Authorization", &format!("Bearer {k}"));
        }
        let body = json!({"model": model, "messages": messages, "stream": true});
        let res = match req.send(body.to_string()) {
            Ok(r) => r,
            Err(e) => {
                got(Ev::Done {
                    cost: 0.0,
                    error: Some(format!("連不上：{e}")),
                });
                return got(Ev::Exited(None));
            }
        };
        let status = res.status().as_u16();
        let rd = BufReader::new(res.into_body().into_reader());
        if status >= 400 {
            let t: String = rd
                .lines()
                .map_while(Result::ok)
                .collect::<Vec<_>>()
                .join(" ");
            got(Ev::Done {
                cost: 0.0,
                error: Some(format!(
                    "HTTP {status}：{}",
                    t.chars().take(300).collect::<String>()
                )),
            });
            return got(Ev::Exited(None));
        }
        let mut error = None;
        for line in rd.lines() {
            if s.load(Ordering::Relaxed) {
                return;
            }
            match line {
                // 說完了就不用等對方關連線：有的伺服器關得不乾淨，會被當成中斷
                Ok(l) if l.strip_prefix("data:").is_some_and(|d| d.trim() == "[DONE]") => break,
                Ok(l) => {
                    if let Some(t) = sse_text(&l) {
                        got(Ev::Text(t));
                    }
                }
                Err(e) => {
                    error = Some(format!("回答中斷：{e}"));
                    break;
                }
            }
        }
        got(Ev::Done { cost: 0.0, error });
    });
    Call { stop }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn speaks_openai() {
        assert_eq!(
            sse_text(r#"data: {"choices":[{"delta":{"content":"你"}}]}"#).as_deref(),
            Some("你")
        );
        assert_eq!(sse_text("data: [DONE]"), None);
        assert_eq!(sse_text(": ping"), None);
        assert_eq!(endpoint("https://x/v1/"), "https://x/v1/chat/completions");
        assert!(
            url_ok("https://api.x")
                && url_ok("http://localhost:11434/v1")
                && url_ok("http://127.0.0.1/v1")
                && url_ok("http://[::1]:8080")
                && !url_ok("http://1.2.3.4/v1")
                && !url_ok("http://localhost.evil.com/v1")
                && !url_ok("http://localhost@evil.com")
                && !url_ok("http://127.0.0.1.nip.io")
        );
        let h = vec![
            json!({"role": "user", "parts": [{"type": "text", "text": "a"}]}),
            json!({"role": "assistant", "parts": [{"type": "tool"}, {"type": "text", "text": "b"}]}),
        ];
        let m = messages(&h, "c", &[]);
        assert_eq!(m.len(), 3);
        assert_eq!(m[1]["content"], "b");
        let pic = json!({"type": "image", "source": {"media_type": "image/png", "data": "AA"}});
        let asked = json!({"role": "user", "parts": [pic, {"type": "text", "text": "看"}]});
        assert_eq!(messages(std::slice::from_ref(&asked), "c", &[])[0]["content"], "看"); // 沒回答過：圖不再送
        let m = messages(&[asked, json!({"role": "assistant", "parts": [{"type": "text", "text": "好"}]})], "c", &[]);
        assert_eq!(m[0]["content"][0]["image_url"]["url"], "data:image/png;base64,AA");
        assert_eq!(m[0]["content"][1]["text"], "看");
    }
}
