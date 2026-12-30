//! 聊天的匯入匯出：來源（SSH、AI 網址、ACP）、名字和圖示、釘選和改過的標題、預設模型、
//! 聊天相關的設定、我們自己存的對話（agy、Copilot、AI 網址），可以選擇連 API 金鑰一起。
//! Claude Code 的對話紀錄是 Claude Code 自己的檔案，不在這裡面。
//!
//! 檔案是 zip：`chat-backup.json` ＋ `icons/` ＋ `chats/<來源>/<編號>.json`。

use super::prefs::Prefs;
use crate::config::{self, Config};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::{
    collections::BTreeMap,
    fs,
    io::{Cursor, Read, Write},
    path::Path,
};

const FORMAT: &str = "kintoun-chat-1";
/// 單一檔案最多 50 MB（防止被塞爆）
const MAX_ENTRY: u64 = 50 << 20;
/// 全部解開最多 1 GB
const MAX_TOTAL: usize = 1 << 30;

#[derive(Serialize, Deserialize, Default)]
#[serde(default)]
struct Settings {
    glass: String,
    chat_at_login: bool,
    hotkey: bool,
    hotkey_keys: String,
    send_key: String,
    speech_lang: String,
    chat_theme: String,
    chat_font: u32,
    chat_font_family: String,
    chat_code_font: String,
    chat_font_weight: u32,
    chat_line_height: u32,
    chat_letter_spacing: i32,
    /// 2.1 之後加的文字設定；舊的備份沒有，就保留現在的值
    chat_scheme: Option<String>,
    chat_bold_weight: Option<u32>,
    chat_ligatures: Option<bool>,
    chat_fallback_font: Option<String>,
    chat_code_scale: Option<u32>,
    chat_width: Option<u32>,
    chat_para: Option<u32>,
    /// 背景圖在 zip 裡的名字（`bg/檔名`）
    chat_bg: String,
    chat_bg_opacity: u32,
    chat_bg_fit: String,
    chat_bg_zoom: u32,
    chat_bg_x: i32,
    chat_bg_y: i32,
    chat_bg_blur: u32,
    chat_pet: bool,
    chat_pet_corner: String,
    chat_pet_size: u32,
    chat_mini_w: u32,
    chat_mini_h: u32,
}

#[derive(Serialize, Deserialize, Default)]
#[serde(default)]
struct Manifest {
    format: String,
    app: String,
    /// chat.json 的內容；圖示路徑換成 `icons/檔名`
    prefs: Value,
    settings: Settings,
    /// 來源編號 → API 金鑰（明碼！只有勾選時才有）
    keys: BTreeMap<String, String>,
}

/// 檔名只留安全的字（不能有路徑）
fn safe_name(s: &str) -> Option<String> {
    let n = Path::new(s).file_name()?.to_str()?;
    (!n.is_empty() && !n.starts_with('.') && n.chars().all(|c| c.is_ascii_alphanumeric() || "-_.".contains(c)))
        .then(|| n.to_owned())
}

/// 匯出；回傳要顯示的結果
pub fn export(out: &Path, cfg: &Config, with_keys: bool) -> Result<String, String> {
    let prefs = Prefs::load();
    let mut pv = serde_json::to_value(&prefs).map_err(|e| e.to_string())?;
    let mut z = zip::ZipWriter::new(Cursor::new(Vec::new()));
    let opt = zip::write::SimpleFileOptions::default().compression_method(zip::CompressionMethod::Deflated);
    let io = |e: std::io::Error| e.to_string();
    let zerr = |e: zip::result::ZipError| e.to_string();

    // 圖示
    let mut icons = 0;
    if let Some(m) = pv["sources"].as_object_mut() {
        for s in m.values_mut() {
            let Some(p) = s["icon"].as_str().map(str::to_owned) else { continue };
            let (Some(n), Ok(b)) = (safe_name(&p), fs::read(&p)) else {
                s["icon"] = Value::Null;
                continue;
            };
            z.start_file(format!("icons/{n}"), opt).map_err(zerr)?;
            z.write_all(&b).map_err(io)?;
            s["icon"] = Value::String(format!("icons/{n}"));
            icons += 1;
        }
    }

    // 金鑰
    let mut keys = BTreeMap::new();
    if with_keys {
        for a in prefs.added.iter().filter(|a| a.kind == "api") {
            if let Some(k) = super::api::key(&a.id) {
                keys.insert(a.id.clone(), k);
            }
        }
    }

    // 我們自己存的對話
    let (mut chats, mut total) = (0, 0);
    if let Ok(rd) = fs::read_dir(config::dir().join("chats")) {
        for d in rd.flatten().filter(|d| d.path().is_dir()) {
            let src = d.file_name().to_string_lossy().into_owned();
            // 已經移除的來源，留在硬碟上的對話不要跟著匯出
            let gone = !src.starts_with("local-") && !prefs.added.iter().any(|a| a.id == src);
            if gone || !super::store::ok(&src) {
                continue;
            }
            for f in fs::read_dir(d.path()).map_err(io)?.flatten() {
                let n = f.file_name().to_string_lossy().into_owned();
                let Some(id) = n.strip_suffix(".json") else { continue };
                if !super::store::ok(id) {
                    continue;
                }
                // 匯入時有大小上限：放不下的先拿掉圖片，還是太大就不放，不然整份備份都還原不了
                let mut b = fs::read(f.path()).map_err(io)?;
                let big = |b: &[u8]| b.len() as u64 > MAX_ENTRY || total + b.len() > MAX_TOTAL - (200 << 20);
                if big(&b) {
                    b = no_images(&b).unwrap_or_default();
                }
                if b.is_empty() || big(&b) {
                    continue;
                }
                total += b.len();
                z.start_file(format!("chats/{src}/{n}"), opt).map_err(zerr)?;
                z.write_all(&b).map_err(io)?;
                chats += 1;
            }
        }
    }

    // 背景圖
    let mut bg = String::new();
    if let (Some(n), Ok(b)) = (safe_name(&cfg.chat_bg), fs::read(&cfg.chat_bg)) {
        z.start_file(format!("bg/{n}"), opt).map_err(zerr)?;
        z.write_all(&b).map_err(io)?;
        bg = format!("bg/{n}");
    }

    let m = Manifest {
        format: FORMAT.into(),
        app: env!("CARGO_PKG_VERSION").into(),
        prefs: pv,
        settings: Settings {
            glass: cfg.glass.clone(),
            chat_at_login: cfg.chat_at_login,
            hotkey: cfg.hotkey,
            hotkey_keys: cfg.hotkey_keys.clone(),
            send_key: cfg.send_key.clone(),
            speech_lang: cfg.speech_lang.clone(),
            chat_theme: cfg.chat_theme.clone(),
            chat_font: cfg.chat_font,
            chat_font_family: cfg.chat_font_family.clone(),
            chat_code_font: cfg.chat_code_font.clone(),
            chat_font_weight: cfg.chat_font_weight,
            chat_line_height: cfg.chat_line_height,
            chat_letter_spacing: cfg.chat_letter_spacing,
            chat_scheme: Some(cfg.chat_scheme.clone()),
            chat_bold_weight: Some(cfg.chat_bold_weight),
            chat_ligatures: Some(cfg.chat_ligatures),
            chat_fallback_font: Some(cfg.chat_fallback_font.clone()),
            chat_code_scale: Some(cfg.chat_code_scale),
            chat_width: Some(cfg.chat_width),
            chat_para: Some(cfg.chat_para),
            chat_bg: bg,
            chat_bg_opacity: cfg.chat_bg_opacity,
            chat_bg_fit: cfg.chat_bg_fit.clone(),
            chat_bg_zoom: cfg.chat_bg_zoom,
            chat_bg_x: cfg.chat_bg_x,
            chat_bg_y: cfg.chat_bg_y,
            chat_bg_blur: cfg.chat_bg_blur,
            chat_pet: cfg.chat_pet,
            chat_pet_corner: cfg.chat_pet_corner.clone(),
            chat_pet_size: cfg.chat_pet_size,
            chat_mini_w: cfg.chat_mini_w,
            chat_mini_h: cfg.chat_mini_h,
        },
        keys,
    };
    z.start_file("chat-backup.json", opt).map_err(zerr)?;
    z.write_all(&serde_json::to_vec_pretty(&m).map_err(|e| e.to_string())?).map_err(io)?;
    fs::write(out, z.finish().map_err(zerr)?.into_inner()).map_err(|e| format!("存不進去：{e}"))?;
    Ok(format!(
        "已匯出：{} 個自己加的來源、{icons} 個圖示、{chats} 段對話{}",
        prefs.added.len(),
        if with_keys { format!("、{} 把金鑰", m.keys.len()) } else { String::new() }
    ))
}

/// 對話紀錄拿掉圖片，只留文字
fn no_images(b: &[u8]) -> Option<Vec<u8>> {
    let mut l: super::store::Log = serde_json::from_slice(b).ok()?;
    for m in &mut l.messages {
        if let Some(p) = m["parts"].as_array_mut() {
            p.retain(|p| p["type"] != "image");
        }
    }
    serde_json::to_vec(&l).ok()
}

fn read_entry(z: &mut zip::ZipArchive<fs::File>, i: usize) -> Result<(String, Vec<u8>), String> {
    let f = z.by_index(i).map_err(|e| e.to_string())?;
    if f.size() > MAX_ENTRY {
        return Err("備份裡有太大的檔案".into());
    }
    let name = f.name().to_owned();
    let mut b = Vec::new();
    f.take(MAX_ENTRY + 1).read_to_end(&mut b).map_err(|e| e.to_string())?;
    if b.len() as u64 > MAX_ENTRY {
        return Err("備份裡有太大的檔案".into()); // 檔頭寫的大小不可信
    }
    Ok((name, b))
}

/// 匯入：整份取代現在的聊天設定（舊的 chat.json 留一份 chat.json.bak）。改了 cfg 裡聊天相關的欄位。
pub fn import(p: &Path, cfg: &mut Config) -> Result<String, String> {
    const NOT: &str = "這不是 Kumohane AI 的聊天備份檔，或檔案已經損壞";
    let f = fs::File::open(p).map_err(|e| e.to_string())?;
    let mut z = zip::ZipArchive::new(f).map_err(|_| NOT.to_owned())?;
    let mut manifest: Option<Manifest> = None;
    let mut icons: BTreeMap<String, Vec<u8>> = BTreeMap::new();
    let mut chats: Vec<(String, String, Vec<u8>)> = Vec::new();
    let mut bg_file: Option<(String, Vec<u8>)> = None;
    let mut total = 0;
    for i in 0..z.len() {
        let (name, b) = read_entry(&mut z, i)?;
        total += b.len();
        if total > MAX_TOTAL {
            return Err("備份檔太大".into());
        }
        let parts: Vec<&str> = name.split('/').collect();
        match parts.as_slice() {
            ["chat-backup.json"] => manifest = Some(serde_json::from_slice(&b).map_err(|_| NOT.to_owned())?),
            ["bg", n] => {
                if let Some(n) = safe_name(n) {
                    bg_file = Some((n, b));
                }
            }
            ["icons", n] => {
                if let Some(n) = safe_name(n) {
                    icons.insert(n, b);
                }
            }
            ["chats", src, n] => {
                if let Some(id) = n.strip_suffix(".json")
                    && super::store::ok(src)
                    && super::store::ok(id)
                    && serde_json::from_slice::<Value>(&b).is_ok()
                {
                    chats.push(((*src).to_owned(), id.to_owned(), b));
                }
            }
            _ => {}
        }
    }
    let m = manifest.filter(|m| m.format == FORMAT).ok_or(NOT)?;
    let mut pv = m.prefs;

    // 圖示放回 chat-icons/
    let dir = config::dir().join("chat-icons");
    if let Some(map) = pv["sources"].as_object_mut() {
        for s in map.values_mut() {
            let file = s["icon"].as_str().and_then(|x| x.strip_prefix("icons/")).and_then(safe_name);
            s["icon"] = match file.and_then(|n| icons.get(&n).map(|b| (n, b))) {
                Some((n, b)) => {
                    fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
                    let dest = dir.join(n);
                    fs::write(&dest, b).map_err(|e| e.to_string())?;
                    Value::String(dest.to_string_lossy().into_owned())
                }
                None => Value::Null,
            };
        }
    }
    let mut prefs: Prefs = serde_json::from_value(pv).map_err(|_| NOT.to_owned())?;
    // 備份可能是別人給的：不合規定的自訂來源（例如會被 ssh 當成選項的主機）直接拿掉，會執行指令的先停用
    prefs.untrust(&Prefs::load(), |id| m.keys.contains_key(id));

    // 金鑰放回鑰匙圈（只放備份裡有的來源）
    let mut keys = 0;
    for (id, k) in &m.keys {
        if prefs.added.iter().any(|a| &a.id == id && a.kind == "api") {
            super::api::set_key(id, k).map_err(|e| format!("金鑰存不進鑰匙圈：{e}"))?;
            keys += 1;
        }
    }

    // 對話
    let mut kept = 0;
    for (src, id, b) in &chats {
        // 這台電腦上的比較新：留著，不要被舊備份蓋掉
        let time = serde_json::from_slice::<super::store::Log>(b).map_or(0, |l| l.time);
        if super::store::load(src, id).is_some_and(|l| l.time > time) {
            kept += 1;
            continue;
        }
        if let Some(d) = super::store::dir(src) {
            fs::create_dir_all(&d).map_err(|e| e.to_string())?;
            fs::write(d.join(format!("{id}.json")), b).map_err(|e| e.to_string())?;
        }
    }

    let file = Prefs::file();
    if file.exists() {
        let _ = fs::copy(&file, file.with_extension("json.bak"));
    }
    prefs.save();
    if let Some(e) = super::store::take_error() {
        return Err(e);
    }

    let s = m.settings;
    if !s.glass.is_empty() {
        cfg.glass = s.glass;
        cfg.chat_at_login = s.chat_at_login;
        cfg.hotkey = s.hotkey;
        cfg.hotkey_keys = s.hotkey_keys;
        cfg.send_key = s.send_key;
        cfg.speech_lang = s.speech_lang;
        cfg.chat_theme = s.chat_theme;
        cfg.chat_font = s.chat_font;
        cfg.chat_font_family = s.chat_font_family;
        cfg.chat_code_font = s.chat_code_font;
        cfg.chat_font_weight = s.chat_font_weight;
        cfg.chat_line_height = s.chat_line_height;
        cfg.chat_letter_spacing = s.chat_letter_spacing;
        if let Some(v) = s.chat_scheme {
            cfg.chat_scheme = v;
        }
        if let Some(v) = s.chat_bold_weight {
            cfg.chat_bold_weight = v;
        }
        if let Some(v) = s.chat_ligatures {
            cfg.chat_ligatures = v;
        }
        if let Some(v) = s.chat_fallback_font {
            cfg.chat_fallback_font = v;
        }
        if let Some(v) = s.chat_code_scale {
            cfg.chat_code_scale = v;
        }
        if let Some(v) = s.chat_width {
            cfg.chat_width = v;
        }
        if let Some(v) = s.chat_para {
            cfg.chat_para = v;
        }
        cfg.chat_bg_opacity = s.chat_bg_opacity;
        cfg.chat_bg_fit = s.chat_bg_fit;
        cfg.chat_bg_zoom = s.chat_bg_zoom;
        cfg.chat_bg_x = s.chat_bg_x;
        cfg.chat_bg_y = s.chat_bg_y;
        cfg.chat_bg_blur = s.chat_bg_blur;
        cfg.chat_pet = s.chat_pet;
        cfg.chat_pet_corner = s.chat_pet_corner;
        cfg.chat_pet_size = s.chat_pet_size;
        cfg.chat_mini_w = s.chat_mini_w;
        cfg.chat_mini_h = s.chat_mini_h;
        cfg.chat_bg = match bg_file.filter(|(n, _)| s.chat_bg == format!("bg/{n}")) {
            Some((n, b)) => {
                let d = config::dir().join("chat-bg");
                fs::create_dir_all(&d).map_err(|e| e.to_string())?;
                fs::write(d.join(&n), b).map_err(|e| e.to_string())?;
                d.join(n).to_string_lossy().into_owned()
            }
            None => String::new(),
        };
    }
    Ok(format!(
        "已匯入：{} 個自己加的來源、{} 段對話{}",
        prefs.added.len(),
        chats.len() - kept,
        if keys > 0 { format!("、{keys} 把金鑰") } else { String::new() }
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    /// 實際寫檔和鑰匙圈：要自己跑
    /// `KINTOUN_DIR=暫存資料夾 cargo test backup_round_trip -- --ignored --test-threads=1`
    #[test]
    #[ignore]
    fn backup_round_trip() {
        let d = config::dir();
        assert!(std::env::var_os("KINTOUN_DIR").is_some(), "要設 KINTOUN_DIR");
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(d.join("chats/api-test1")).unwrap();
        fs::write(d.join("chats/api-test1/c1.json"), br#"{"messages":[]}"#).unwrap();
        let icon = d.join("pic.png");
        fs::write(&icon, b"PNGDATA").unwrap();
        let mut p = Prefs::default();
        p.added.push(super::super::prefs::Added { id: "api-test1".into(), kind: "api".into(), name: "測試".into(), url: "https://x".into(), model: "m".into(), ..Default::default() });
        p.source("api-test1").icon = Some(icon.to_string_lossy().into_owned());
        p.pinned.push("abc".into());
        p.save();
        super::super::api::set_key("api-test1", "sk-secret").unwrap();
        let cfg = Config { chat_font: 18, chat_theme: "dark".into(), ..Config::default() };
        let out = d.with_extension("chatbackup");
        let msg = export(&out, &cfg, true).unwrap();
        assert!(msg.contains("1 把金鑰"), "{msg}");

        // 全部清掉再匯入
        super::super::api::set_key("api-test1", "").unwrap();
        fs::remove_dir_all(&d).unwrap();
        let mut c2 = Config::default();
        let msg = import(&out, &mut c2).unwrap();
        assert!(msg.contains("1 段對話") && msg.contains("1 把金鑰"), "{msg}");
        assert_eq!((c2.chat_font, c2.chat_theme.as_str()), (18, "dark"));
        let p2 = Prefs::load();
        assert_eq!(p2.added.len(), 1);
        assert_eq!(p2.pinned, vec!["abc".to_string()]);
        let ic = p2.sources["api-test1"].icon.clone().unwrap();
        assert!(ic.contains("chat-icons"), "{ic}");
        assert_eq!(fs::read(ic).unwrap(), b"PNGDATA");
        assert!(d.join("chats/api-test1/c1.json").exists());
        assert_eq!(super::super::api::key("api-test1").as_deref(), Some("sk-secret"));
        super::super::api::set_key("api-test1", "").unwrap();
        let _ = fs::remove_file(out);
    }

    #[test]
    fn big_chats_lose_only_their_images() {
        let b = br#"{"title":"t","cwd":"","time":1,"messages":[{"role":"user","parts":[{"type":"image","source":{}},{"type":"text","text":"hi"}]}]}"#;
        let l: super::super::store::Log = serde_json::from_slice(&no_images(b).unwrap()).unwrap();
        assert_eq!(l.messages[0]["parts"], serde_json::json!([{"type":"text","text":"hi"}]));
    }

    #[test]
    fn safe_names_only() {
        assert_eq!(safe_name("/a/b/ssh-1-2.png").as_deref(), Some("ssh-1-2.png"));
        assert_eq!(safe_name("../x.png").as_deref(), Some("x.png"));
        assert_eq!(safe_name(".hidden"), None);
        assert_eq!(safe_name("a b.png"), None);
    }
}
