//! 開聊天視窗：只開一個（已經開著就叫它到最前面）、請開著的視窗換到某段對話

use super::Event;
use std::{
    io::Write,
    process::{Command, Stdio},
    sync::mpsc,
    thread,
};

/// 只開一個聊天視窗：已經有的話叫它到最前面，然後這次就結束
pub(super) fn single(tx: &mpsc::Sender<Event>, mini: bool, port_file: &str) -> bool {
    use std::io::{BufRead, BufReader};
    use std::net::{Ipv4Addr, TcpListener, TcpStream};
    let file = crate::config::dir().join(port_file);
    if let Some(port) = std::fs::read_to_string(&file)
        .ok()
        .and_then(|p| p.trim().parse::<u16>().ok())
        && let Ok(mut s) = TcpStream::connect_timeout(&(Ipv4Addr::LOCALHOST, port).into(), std::time::Duration::from_secs(1))
    {
        // 舊的埠可能被別的程式拿去用了、不會回答：最多等 2 秒就自己開
        let _ = s.set_read_timeout(Some(std::time::Duration::from_secs(2)));
        let _ = writeln!(s, "kintoun-focus{}", if mini { " mini" } else { "" });
        let mut r = String::new();
        if BufReader::new(s).read_line(&mut r).is_ok() && r.trim() == "ok" {
            return false;
        }
    }
    let Ok(l) = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)) else {
        return true;
    };
    if let Ok(a) = l.local_addr() {
        let _ = std::fs::create_dir_all(crate::config::dir());
        let _ = std::fs::write(&file, a.port().to_string());
    }
    let tx = tx.clone();
    thread::spawn(move || {
        for s in l.incoming().flatten() {
            let mut line = String::new();
            let _ = s.set_read_timeout(Some(std::time::Duration::from_secs(2)));
            let Ok(c) = s.try_clone() else { continue };
            let l = if BufReader::new(c).read_line(&mut line).is_ok() {
                line.trim()
            } else {
                ""
            };
            if l == "kintoun-focus" || l == "kintoun-focus mini" {
                let _ = writeln!(&s, "ok");
                let _ = tx.send(Event::Focus(l.ends_with("mini")));
            } else if l == "kintoun-restart" {
                let _ = writeln!(&s, "ok");
                let _ = tx.send(Event::Restart);
            } else if let Some(k) = l.strip_prefix("kintoun-open ") {
                let _ = writeln!(&s, "ok");
                let _ = tx.send(Event::OpenKey(k.to_string()));
            }
        }
    });
    true
}

/// 請聊天視窗打開這段對話：開著就叫它換過去，沒開就打開一個
pub(super) fn open_in_chat(key: &str) {
    use std::io::{BufRead, BufReader};
    use std::net::{Ipv4Addr, TcpStream};
    let file = crate::config::dir().join("chat.port");
    if let Some(port) = std::fs::read_to_string(&file).ok().and_then(|p| p.trim().parse::<u16>().ok())
        && let Ok(mut s) = TcpStream::connect_timeout(&(Ipv4Addr::LOCALHOST, port).into(), std::time::Duration::from_secs(1))
    {
        let _ = s.set_read_timeout(Some(std::time::Duration::from_secs(2)));
        let _ = writeln!(s, "kintoun-open {key}");
        let mut r = String::new();
        if BufReader::new(s).read_line(&mut r).is_ok() && r.trim() == "ok" {
            return;
        }
    }
    open_chat_window(Some(key));
}

/// 請開著的聊天視窗重開（換了玻璃效果）；沒開就什麼都不做
pub fn restart_window() {
    use std::io::{BufRead, BufReader};
    use std::net::{Ipv4Addr, TcpStream};
    let file = crate::config::dir().join("chat.port");
    if let Some(port) = std::fs::read_to_string(&file).ok().and_then(|p| p.trim().parse::<u16>().ok())
        && let Ok(mut s) = TcpStream::connect_timeout(&(Ipv4Addr::LOCALHOST, port).into(), std::time::Duration::from_secs(1))
    {
        let _ = s.set_read_timeout(Some(std::time::Duration::from_secs(2)));
        let _ = writeln!(s, "kintoun-restart");
        let mut r = String::new();
        let _ = BufReader::new(s).read_line(&mut r);
    }
}

pub(super) fn open_chat_window(key: Option<&str>) {
    let Ok(me) = std::env::current_exe() else { return };
    let mut c = Command::new(me);
    c.arg("--chat").stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null());
    if let Some(k) = key {
        c.env("KINTOUN_CHAT_OPEN", k);
    }
    if let Ok(mut child) = c.spawn() {
        thread::spawn(move || {
            let _ = child.wait();
        });
    }
}
