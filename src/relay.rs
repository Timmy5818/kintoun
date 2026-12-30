//! AI API 轉接：在本機開一個網址，原封不動轉送到使用者設定的 API，順便知道 AI 正在回覆。
//! 只接受這台電腦的連線；不記錄內容，也不記錄金鑰。

use crate::{
    config::Config,
    sessions::{self, Act},
};
use std::{
    io::{BufWriter, Read, Write},
    net::{Ipv4Addr, TcpListener, TcpStream},
    sync::{
        Arc, Mutex,
        atomic::{AtomicUsize, Ordering},
    },
    thread,
    time::{Duration, Instant},
};

pub const PORT: u16 = 47821;
const MAX_BODY: usize = 64 * 1024 * 1024;
const MAX_CONN: usize = 32;

type Targets = Arc<Mutex<Vec<(u32, String)>>>;

#[derive(Default)]
pub struct Relay {
    targets: Targets,
    running: bool,
    pub error: Option<String>,
}

impl Relay {
    /// 設定改變時呼叫；第一次有需要時才開始監聽
    pub fn update(&mut self, c: &Config) {
        let list: Vec<_> = c
            .custom
            .iter()
            .filter(|x| c.ai_on && x.on && x.relay && valid(&x.url))
            .map(|x| (x.id, x.url.trim_end_matches('/').to_owned()))
            .collect();
        let need = !list.is_empty();
        *self.targets.lock().unwrap_or_else(|e| e.into_inner()) = list;
        self.error = None;
        if need && !self.running {
            match TcpListener::bind((Ipv4Addr::LOCALHOST, PORT)) {
                Ok(l) => {
                    self.running = true;
                    let t = self.targets.clone();
                    thread::spawn(move || serve(&l, &t));
                }
                Err(e) => self.error = Some(e.to_string()),
            }
        }
    }
}

fn valid(url: &str) -> bool {
    url.parse::<ureq::http::Uri>()
        .is_ok_and(|u| matches!(u.scheme_str(), Some("http" | "https")) && u.host().is_some())
}

fn serve(l: &TcpListener, targets: &Targets) {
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
    let open = Arc::new(AtomicUsize::new(0));
    for s in l.incoming().flatten() {
        if open.fetch_add(1, Ordering::Relaxed) >= MAX_CONN {
            open.fetch_sub(1, Ordering::Relaxed);
            continue;
        }
        let (agent, targets, open) = (agent.clone(), targets.clone(), open.clone());
        thread::spawn(move || {
            let _ = handle(&s, &agent, &targets);
            open.fetch_sub(1, Ordering::Relaxed);
        });
    }
}

struct Head {
    method: String,
    path: String,
    headers: Vec<(String, Vec<u8>)>,
}

impl Head {
    fn get(&self, name: &str) -> Option<&str> {
        let h = self
            .headers
            .iter()
            .find(|h| h.0.eq_ignore_ascii_case(name))?;
        std::str::from_utf8(&h.1).ok()
    }
}

fn read_head(s: &mut impl Read) -> Option<(Head, Vec<u8>)> {
    let (mut buf, mut tmp) = (Vec::new(), [0u8; 4096]);
    loop {
        let n = s.read(&mut tmp).ok().filter(|n| *n > 0)?;
        buf.extend_from_slice(&tmp[..n]);
        let mut hs = [httparse::EMPTY_HEADER; 100];
        let mut r = httparse::Request::new(&mut hs);
        match r.parse(&buf).ok()? {
            httparse::Status::Complete(end) => {
                let head = Head {
                    method: r.method?.to_owned(),
                    path: r.path?.to_owned(),
                    headers: r
                        .headers
                        .iter()
                        .map(|h| (h.name.to_owned(), h.value.to_vec()))
                        .collect(),
                };
                return Some((head, buf.split_off(end)));
            }
            httparse::Status::Partial if buf.len() > 128 * 1024 => return None,
            httparse::Status::Partial => {}
        }
    }
}

fn read_body(s: &mut impl Read, h: &Head, got: Vec<u8>) -> Option<Vec<u8>> {
    if h.get("transfer-encoding")
        .is_some_and(|t| t.to_ascii_lowercase().contains("chunked"))
    {
        let mut r = std::io::Cursor::new(got).chain(s);
        let mut out = Vec::new();
        loop {
            let mut line = Vec::new();
            let mut b = [0u8];
            while !line.ends_with(b"\r\n") {
                r.read_exact(&mut b).ok()?;
                line.push(b[0]);
                if line.len() > 1024 {
                    return None;
                }
            }
            let size = std::str::from_utf8(&line)
                .ok()?
                .split(';')
                .next()?
                .trim()
                .to_owned();
            let n = usize::from_str_radix(&size, 16).ok()?;
            if out.len().checked_add(n)? > MAX_BODY {
                return None;
            }
            let at = out.len();
            out.resize(at + n, 0);
            r.read_exact(&mut out[at..]).ok()?;
            r.read_exact(&mut [0u8; 2]).ok()?;
            if n == 0 {
                return Some(out);
            }
        }
    }
    let n: usize = h
        .get("content-length")
        .map_or(Some(0), |v| v.trim().parse().ok())?;
    if n > MAX_BODY {
        return None;
    }
    let mut out = got;
    out.truncate(n);
    let at = out.len();
    out.resize(n, 0);
    s.read_exact(&mut out[at..]).ok()?;
    Some(out)
}

/// 網頁不能偷偷利用這個網址：只接受本機的網址與來源
fn local(h: &Head) -> bool {
    let is_local = |host: &str| {
        let host = host.rsplit_once(':').map_or(host, |(a, p)| {
            if p.bytes().all(|b| b.is_ascii_digit()) {
                a
            } else {
                host
            }
        });
        matches!(host, "127.0.0.1" | "localhost" | "[::1]")
    };
    let origin = h.get("origin").is_none_or(|o| {
        match o
            .strip_prefix("http://")
            .or_else(|| o.strip_prefix("https://"))
        {
            Some(host) => is_local(host),
            None => o != "null", // app://、vscode-file:// 這類桌面程式
        }
    });
    h.get("host").is_some_and(is_local) && origin
}

fn reply(mut s: &TcpStream, code: u16, msg: &str) -> std::io::Result<()> {
    let body = format!("{{\"error\":{{\"message\":\"{msg}\"}}}}");
    write!(
        s,
        "HTTP/1.1 {code} Relay\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",
        body.len()
    )
}

const HOP: [&str; 10] = [
    "connection",
    "keep-alive",
    "proxy-authenticate",
    "proxy-authorization",
    "te",
    "trailer",
    "transfer-encoding",
    "upgrade",
    "content-length",
    "expect",
];

fn handle(s: &TcpStream, agent: &ureq::Agent, targets: &Targets) -> std::io::Result<()> {
    s.set_read_timeout(Some(Duration::from_secs(30)))?;
    s.set_nodelay(true)?;
    let mut r = s;
    let Some((h, rest)) = read_head(&mut r) else {
        return Ok(());
    };
    if !local(&h) {
        return reply(s, 403, "only local apps can use this address");
    }
    // /<編號>/v1/… → 設定的網址/…
    let mut it = h.path.trim_start_matches('/').splitn(2, '/');
    let id = it.next().and_then(|i| i.parse::<u32>().ok());
    let tail = it.next().unwrap_or("");
    let tail = tail
        .strip_prefix("v1")
        .filter(|t| t.is_empty() || t.starts_with(['/', '?']))
        .unwrap_or("");
    let base = {
        let t = targets.lock().unwrap_or_else(|e| e.into_inner());
        t.iter()
            .find(|(i, _)| Some(*i) == id)
            .map(|(_, u)| u.clone())
    };
    let (Some(id), Some(base)) = (id, base) else {
        return reply(s, 404, "this connection is off or was deleted");
    };
    if h.get("expect").is_some() {
        (&*s).write_all(b"HTTP/1.1 100 Continue\r\n\r\n")?;
    }
    let Some(body) = read_body(&mut r, &h, rest) else {
        return reply(s, 400, "could not read the request");
    };

    let from = format!("custom-{id}");
    let chat = h.method == "POST";
    if chat {
        sessions::set(&from, Act::Think);
    }
    let result = forward(s, agent, &h, &format!("{base}{tail}"), body, || {
        if chat {
            sessions::set(&from, Act::Think);
        }
    });
    if chat {
        sessions::set(&from, Act::Done);
    }
    result
}

fn forward(
    s: &TcpStream,
    agent: &ureq::Agent,
    h: &Head,
    url: &str,
    body: Vec<u8>,
    alive: impl Fn(),
) -> std::io::Result<()> {
    let mut b = ureq::http::Request::builder()
        .method(h.method.as_str())
        .uri(url);
    for (k, v) in &h.headers {
        let low = k.to_ascii_lowercase();
        if !HOP.contains(&low.as_str()) && low != "host" {
            b = b.header(k.as_str(), v.as_slice());
        }
    }
    let sent = if body.is_empty() && h.method != "POST" {
        b.body(())
            .map_err(ureq::Error::from)
            .and_then(|r| agent.run(r))
    } else {
        b.body(body)
            .map_err(ureq::Error::from)
            .and_then(|r| agent.run(r))
    };
    let res = match sent {
        Ok(r) => r,
        Err(_) => return reply(s, 502, "could not reach the API address set in Kumohane AI"),
    };
    let mut w = BufWriter::new(s);
    write!(
        w,
        "HTTP/1.1 {} {}\r\n",
        res.status().as_u16(),
        res.status().canonical_reason().unwrap_or("OK")
    )?;
    for (k, v) in res.headers() {
        if !HOP.contains(&k.as_str()) {
            w.write_all(k.as_str().as_bytes())?;
            w.write_all(b": ")?;
            w.write_all(v.as_bytes())?;
            w.write_all(b"\r\n")?;
        }
    }
    w.write_all(b"Transfer-Encoding: chunked\r\nConnection: close\r\n\r\n")?;
    w.flush()?;
    let mut rd = res.into_body().into_reader();
    let (mut buf, mut last) = ([0u8; 16 * 1024], Instant::now());
    loop {
        let n = rd.read(&mut buf)?;
        if last.elapsed() > Duration::from_secs(20) {
            last = Instant::now();
            alive();
        }
        // 收到多少就立刻送多少，逐字顯示才不會卡住
        write!(w, "{n:x}\r\n")?;
        w.write_all(&buf[..n])?;
        w.write_all(b"\r\n")?;
        w.flush()?;
        if n == 0 {
            return Ok(());
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn head(hs: &[(&str, &str)]) -> Head {
        Head {
            method: "POST".into(),
            path: "/".into(),
            headers: hs
                .iter()
                .map(|(a, b)| ((*a).into(), b.as_bytes().to_vec()))
                .collect(),
        }
    }

    #[test]
    fn only_this_computer() {
        assert!(local(&head(&[("Host", "127.0.0.1:47821")])));
        assert!(local(&head(&[
            ("Host", "localhost:47821"),
            ("Origin", "app://chat")
        ])));
        assert!(!local(&head(&[("Host", "evil.com")])));
        assert!(!local(&head(&[
            ("Host", "127.0.0.1:47821"),
            ("Origin", "https://evil.com")
        ])));
        assert!(!local(&head(&[
            ("Host", "127.0.0.1:47821"),
            ("Origin", "https://localhost.evil.com")
        ])));
        assert!(!local(&head(&[])));
        assert!(valid("https://api.openai.com/v1") && !valid("file:///etc") && !valid("x"));
    }

    #[test]
    fn streams_and_keeps_headers() {
        // 假的 API：先送一段，隔 300 毫秒再送一段
        let up = TcpListener::bind("127.0.0.1:0").unwrap();
        let base = format!("http://{}/api", up.local_addr().unwrap());
        thread::spawn(move || {
            let (mut s, _) = up.accept().unwrap();
            let (h, rest) = read_head(&mut s).unwrap();
            let body = read_body(&mut s, &h, rest).unwrap();
            assert_eq!(
                (h.path.as_str(), h.get("authorization")),
                ("/api/chat?x=1", Some("Bearer k"))
            );
            assert_eq!(body, b"hello world");
            s.write_all(b"HTTP/1.1 201 Created\r\nX-Test: yes\r\nTransfer-Encoding: chunked\r\n\r\n3\r\none\r\n").unwrap();
            s.flush().unwrap();
            thread::sleep(Duration::from_millis(300));
            s.write_all(b"3\r\ntwo\r\n0\r\n\r\n").unwrap();
        });
        let l = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = l.local_addr().unwrap();
        let t: Targets = Arc::new(Mutex::new(vec![(5, base)]));
        thread::spawn(move || serve(&l, &t));

        let mut c = TcpStream::connect(addr).unwrap();
        c.write_all(b"PUT /5/v1/chat?x=1 HTTP/1.1\r\nHost: localhost:1\r\nAuthorization: Bearer k\r\nTransfer-Encoding: chunked\r\n\r\n6\r\nhello \r\n5\r\nworld\r\n0\r\n\r\n").unwrap();
        let (mut got, mut tmp, start) = (Vec::new(), [0u8; 1024], Instant::now());
        while !String::from_utf8_lossy(&got).contains("one") {
            let n = c.read(&mut tmp).unwrap();
            assert!(n > 0, "{}", String::from_utf8_lossy(&got));
            got.extend_from_slice(&tmp[..n]);
        }
        assert!(
            start.elapsed() < Duration::from_millis(280),
            "第一段沒有馬上送到"
        );
        c.read_to_end(&mut got).unwrap();
        let text = String::from_utf8(got).unwrap();
        assert!(
            text.starts_with("HTTP/1.1 201")
                && text.contains("x-test: yes")
                && text.contains("two"),
            "{text}"
        );

        let mut c = TcpStream::connect(addr).unwrap();
        c.write_all(b"GET /9/v1/models HTTP/1.1\r\nHost: localhost\r\n\r\n")
            .unwrap();
        let mut s = String::new();
        c.read_to_string(&mut s).unwrap();
        assert!(s.starts_with("HTTP/1.1 404"));
    }
}
