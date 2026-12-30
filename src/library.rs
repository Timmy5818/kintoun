//! 人物庫：內建的悟空，加上使用者匯入的。匯入的檔案都複製到設定資料夾。
//!
//! characters/<id>/character.json、<狀態>.webp|png|gif、<狀態>.thumb.png

use crate::{
    anim::{self, Kind, Report},
    config::{BUILTIN_STATES, Config, GOKU, Profile, StateCfg, dir, is_key, unique},
};
use serde::{Deserialize, Serialize};
use std::{
    collections::BTreeMap,
    fs,
    io::{Cursor, Read, Write},
    path::{Path, PathBuf},
};

/// 內建的人物；後兩個是同一個人固定用某個動作
const BUILTIN: [(&str, &str, Option<&str>); 3] = [
    (GOKU, "悟空", None),
    ("goku-idle", "悟空（站立）", Some("idle")),
    ("goku-happy", "悟空（歡呼）", Some("happy")),
];

/// 內建人物的名字（要翻譯的字串）；自己匯入的人物回傳 None
pub fn builtin_name(name: &str) -> Option<&'static str> {
    BUILTIN.iter().find(|b| b.1 == name).map(|b| b.1)
}

#[derive(Clone, Serialize, Deserialize, Debug)]
pub struct Character {
    pub id: String,
    pub name: String,
    /// 有動畫的狀態
    pub states: Vec<String>,
    #[serde(default, skip_deserializing)]
    pub builtin: bool,
}

pub fn builtin_clip(state: &str) -> &'static [u8] {
    match state {
        "working" => include_bytes!("../packs/goku/clips/working.webp"),
        "happy" => include_bytes!("../packs/goku/clips/happy.webp"),
        "sleeping" => include_bytes!("../packs/goku/clips/sleeping.webp"),
        "waiting" => include_bytes!("../packs/goku/clips/waiting.webp"),
        _ => include_bytes!("../packs/goku/clips/idle.webp"),
    }
}

fn home() -> PathBuf {
    dir().join("characters")
}

fn load(id: &str) -> Option<Character> {
    let b = fs::read(home().join(id).join("character.json")).ok()?;
    let mut c: Character = serde_json::from_slice(&b).ok()?;
    c.id = id.to_owned();
    c.states.retain(|s| is_key(s));
    (!c.states.is_empty()).then_some(c)
}

pub fn list() -> Vec<Character> {
    let mut v: Vec<Character> = BUILTIN
        .iter()
        .map(|(id, name, only)| Character {
            id: (*id).into(),
            name: (*name).into(),
            states: only.map_or_else(
                || BUILTIN_STATES.map(String::from).to_vec(),
                |s| vec![s.into()],
            ),
            builtin: true,
        })
        .collect();
    let mut own: Vec<_> = fs::read_dir(home())
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|e| load(e.file_name().to_str().filter(|n| is_key(n))?))
        .collect();
    own.sort_by(|a, b| a.name.cmp(&b.name));
    v.append(&mut own);
    v
}

fn file(id: &str, state: &str) -> Option<PathBuf> {
    [Kind::WebP, Kind::Png, Kind::Gif]
        .iter()
        .map(|k| home().join(id).join(format!("{state}.{}", k.ext())))
        .find(|p| p.is_file())
}

/// 這個人物在這個狀態要用哪個動畫：該狀態 → 閒置 → 隨便一個
fn pick(c: &Character, state: &str) -> String {
    [state, "idle"]
        .into_iter()
        .find(|s| c.states.iter().any(|x| x == s))
        .map_or_else(|| c.states[0].clone(), str::to_owned)
}

pub enum Source {
    Builtin(&'static [u8]),
    File(PathBuf),
}

impl Source {
    pub fn read(&self) -> Option<Vec<u8>> {
        match self {
            Source::Builtin(b) => Some(b.to_vec()),
            Source::File(p) => {
                // 檔案可能被換掉，大小要再檢查一次
                (fs::metadata(p).ok()?.len() <= anim::MAX_BYTES)
                    .then(|| fs::read(p).ok())
                    .flatten()
            }
        }
    }
}

pub fn source(id: &str, state: &str) -> Source {
    if let Some((.., only)) = BUILTIN.iter().find(|b| b.0 == id) {
        return Source::Builtin(builtin_clip(only.unwrap_or(state)));
    }
    is_key(id)
        .then(|| load(id).and_then(|c| file(id, &pick(&c, state))))
        .flatten()
        .map_or(Source::Builtin(builtin_clip(state)), Source::File)
}

/// 靜態縮圖（只有匯入的人物）
pub fn thumb(id: &str, state: &str) -> Option<Vec<u8>> {
    if !is_key(id) || !is_key(state) {
        return None;
    }
    let c = load(id)?;
    fs::read(
        home()
            .join(id)
            .join(format!("{}.thumb.png", pick(&c, state))),
    )
    .ok()
}

fn make_thumb(r: &Report) -> Option<Vec<u8>> {
    use fast_image_resize::{PixelType, Resizer, images::Image};
    let src = Image::from_vec_u8(r.size, r.size, r.still.clone(), PixelType::U8x4).ok()?;
    let mut dst = Image::new(160, 160, PixelType::U8x4);
    Resizer::new().resize(&src, &mut dst, None).ok()?;
    let mut out = Vec::new();
    let mut e = png::Encoder::new(&mut out, 160, 160);
    e.set_color(png::ColorType::Rgba);
    e.write_header().ok()?.write_image_data(dst.buffer()).ok()?;
    Some(out)
}

/// 匯入結果；`lines` 每一項是（合格嗎, 說明）
#[derive(Serialize, Default, Debug)]
pub struct Outcome {
    pub ok: bool,
    pub lines: Vec<(bool, String)>,
}

impl Outcome {
    pub fn fail(why: impl Into<String>) -> Self {
        Outcome {
            ok: false,
            lines: vec![(false, why.into())],
        }
    }
}

struct Checked {
    state: String,
    kind: Kind,
    bytes: Vec<u8>,
    report: Report,
}

fn save_character(name: &str, clips: &[Checked]) -> std::io::Result<Character> {
    let taken: Vec<String> = list().into_iter().map(|c| c.name).collect();
    let name = unique(name, |n| taken.iter().any(|t| t == n));
    let id = (1..)
        .map(|i| format!("own-{i}"))
        .find(|i| !home().join(i).exists())
        .expect("數字用不完");
    // 先放在旁邊，全部寫好才換上去，不會留下一半的人物
    let tmp = home().join(format!("tmp {id}"));
    let _ = fs::remove_dir_all(&tmp);
    fs::create_dir_all(&tmp)?;
    for c in clips {
        fs::write(tmp.join(format!("{}.{}", c.state, c.kind.ext())), &c.bytes)?;
        if let Some(t) = make_thumb(&c.report) {
            fs::write(tmp.join(format!("{}.thumb.png", c.state)), t)?;
        }
    }
    let states = clips.iter().map(|c| c.state.clone()).collect();
    let c = Character {
        id: id.clone(),
        name,
        states,
        builtin: false,
    };
    fs::write(tmp.join("character.json"), serde_json::to_vec_pretty(&c)?)?;
    fs::rename(tmp, home().join(id))?;
    Ok(c)
}

fn stem(p: &Path) -> String {
    let mut s = p
        .file_stem()
        .map_or_else(String::new, |s| s.to_string_lossy().into_owned());
    s.retain(|c| !c.is_control());
    s.chars().take(20).collect()
}

fn read_limited(p: &Path) -> Result<Vec<u8>, String> {
    let len = fs::metadata(p).map_err(|e| e.to_string())?.len();
    if len > anim::MAX_BYTES {
        return Err(format!("檔案 {} MB 太大：最多 30 MB", len / 1024 / 1024));
    }
    fs::read(p).map_err(|e| e.to_string())
}

/// 只換一個狀態的動畫
pub fn import_one(cfg: &mut Config, state: &str, path: &Path) -> Outcome {
    let bytes = match read_limited(path) {
        Ok(b) => b,
        Err(e) => return Outcome::fail(e),
    };
    let report = anim::check(&bytes);
    if !report.errors.is_empty() {
        return Outcome {
            ok: false,
            lines: report.errors.into_iter().map(|e| (false, e)).collect(),
        };
    }
    let mut lines = vec![(true, describe(&report))];
    lines.extend(report.notes.iter().map(|n| (true, format!("提醒：{n}"))));
    let kind = Kind::of(&bytes).expect("check() 檢查過");
    let clip = Checked {
        state: "idle".into(),
        kind,
        bytes,
        report,
    };
    match save_character(&stem(path), &[clip]) {
        Ok(c) => {
            let name = cfg.profile.clone();
            if let Some(s) = cfg
                .profiles
                .iter_mut()
                .find(|p| p.name == name)
                .and_then(|p| p.states.iter_mut().find(|s| s.key == state))
            {
                s.character = c.id;
            }
            lines.push((true, format!("已加入角色「{}」，並換上", c.name)));
            Outcome { ok: true, lines }
        }
        Err(e) => Outcome::fail(format!("存不進去：{e}")),
    }
}

fn describe(r: &Report) -> String {
    if r.frames == 1 {
        format!("{0}×{0}，靜態圖片", r.size)
    } else {
        format!(
            "{0}×{0}，{1} 格，{2:.1} 秒",
            r.size,
            r.frames,
            r.ms as f64 / 1000.0
        )
    }
}

/// 整套的說明檔（可以不放）
#[derive(Serialize, Deserialize, Default)]
#[serde(default)]
pub struct Pack {
    pub name: String,
    pub away: Option<u16>,
    pub idle: Option<u16>,
    pub done: Option<u16>,
    pub states: Vec<StateCfg>,
}

/// 檔名 → 內容。只認得第一層和「一個資料夾裡面」的檔案，其他忽略
type Files = BTreeMap<String, Vec<u8>>;
const MAX_TOTAL: u64 = 400 * 1024 * 1024;

fn wanted(path: &str) -> Option<String> {
    let name = path.rsplit(['/', '\\']).next()?.to_ascii_lowercase();
    if name.starts_with('.') || path.starts_with("__MACOSX") {
        return None;
    }
    let (s, ext) = name.rsplit_once('.')?;
    let ok = name == "pet.json" || (is_key(s) && ["webp", "png", "apng", "gif"].contains(&ext));
    ok.then_some(name)
}

fn read_zip(p: &Path) -> Result<Files, String> {
    let f = fs::File::open(p).map_err(|e| e.to_string())?;
    let mut z = zip::ZipArchive::new(f).map_err(|_| "這不是 ZIP，或檔案已經損壞".to_owned())?;
    if z.len() > 500 {
        return Err("ZIP 裡的檔案太多".into());
    }
    let (mut out, mut total) = (Files::new(), 0u64);
    for i in 0..z.len() {
        let e = z
            .by_index(i)
            .map_err(|_| "ZIP 已經損壞，或有密碼".to_owned())?;
        let Some(name) = e.is_file().then(|| wanted(e.name())).flatten() else {
            continue;
        };
        // 宣稱的大小不可信，實際讀的時候再限制一次
        let mut b = Vec::new();
        e.take(anim::MAX_BYTES + 1)
            .read_to_end(&mut b)
            .map_err(|_| "ZIP 已經損壞".to_owned())?;
        total += b.len() as u64;
        if total > MAX_TOTAL {
            return Err("解開後太大".into());
        }
        out.insert(name, b);
    }
    Ok(out)
}

fn read_dir(p: &Path) -> Result<Files, String> {
    let mut out = Files::new();
    for e in fs::read_dir(p)
        .map_err(|e| e.to_string())?
        .flatten()
        .take(500)
    {
        let name = e.file_name().to_string_lossy().into_owned();
        if let (true, Some(n)) = (e.path().is_file(), wanted(&name)) {
            out.insert(
                n,
                read_limited(&e.path()).map_err(|w| format!("{name}：{w}"))?,
            );
        }
    }
    Ok(out)
}

/// 匯入整套：新增一個人物和一個設定檔。有一個不合格就整套不匯入
pub fn import_pack(cfg: &mut Config, path: &Path, label: &dyn Fn(&str) -> String) -> Outcome {
    let files = if path.is_dir() {
        read_dir(path)
    } else {
        read_zip(path)
    };
    let mut files = match files {
        Ok(f) => f,
        Err(e) => return Outcome::fail(e),
    };
    let pack: Pack = match files.remove("pet.json").map(|b| serde_json::from_slice(&b)) {
        None => Pack::default(),
        Some(Ok(p)) => p,
        Some(Err(_)) => return Outcome::fail("pet.json 格式不對"),
    };
    let mut lines = vec![];
    let mut clips: Vec<Checked> = vec![];
    for (name, bytes) in files {
        let state = name.rsplit_once('.').expect("wanted() 檢查過").0.to_owned();
        let known =
            BUILTIN_STATES.contains(&state.as_str()) || pack.states.iter().any(|s| s.key == state);
        if !known || clips.iter().any(|c| c.state == state) {
            lines.push((true, format!("{name}：用不到，已略過")));
            continue;
        }
        let title = pack
            .states
            .iter()
            .find(|s| s.key == state && !s.name.is_empty())
            .map_or_else(|| label(&state), |s| s.name.clone());
        let report = anim::check(&bytes);
        if report.errors.is_empty() {
            lines.push((true, format!("{title}：{}", describe(&report))));
            lines.extend(
                report
                    .notes
                    .iter()
                    .map(|n| (true, format!("{title}：提醒，{n}"))),
            );
            let kind = Kind::of(&bytes).expect("check() 檢查過");
            clips.push(Checked {
                state,
                kind,
                bytes,
                report,
            });
        } else {
            lines.push((false, format!("{title}：{}", report.errors.join("；"))));
        }
    }
    if !clips.iter().any(|c| c.state == "idle") && lines.iter().all(|l| l.0) {
        lines.push((false, "找不到 idle（閒置）的動畫，這是必要的".into()));
    }
    if lines.iter().any(|l| !l.0) {
        lines.push((false, "整套都還沒匯入，改好再試一次".into()));
        return Outcome { ok: false, lines };
    }
    let mut name = pack.name.trim().to_owned();
    if name.is_empty() {
        name = stem(path);
    }
    let ch = match save_character(&name.chars().take(20).collect::<String>(), &clips) {
        Ok(c) => c,
        Err(e) => return Outcome::fail(format!("存不進去：{e}")),
    };
    let mut p = Profile {
        name: ch.name.clone(),
        ..Profile::default()
    };
    if !pack.states.is_empty() {
        p.states = pack.states;
        p.away = pack.away.unwrap_or(p.away);
        p.idle = pack.idle.unwrap_or(p.idle);
        p.done = pack.done.unwrap_or(p.done);
    } else {
        // 沒有說明檔：悟空的台詞不適合別的人物
        p.states.iter_mut().for_each(|s| s.lines.clear());
    }
    for s in &mut p.states {
        s.character = ch.id.clone();
    }
    cfg.profiles.push(p);
    cfg.profile = ch.name.clone();
    cfg.sanitize();
    cfg.profile = cfg.profiles.last().expect("剛加入").name.clone();
    lines.push((true, format!("已新增設定檔「{}」，並切換過去", cfg.profile)));
    Outcome { ok: true, lines }
}

/// 把一個設定檔做成可以再匯入的 ZIP
pub fn export_pack(p: &Profile, out: &Path) -> std::io::Result<()> {
    let mut z = zip::ZipWriter::new(Cursor::new(Vec::new()));
    let opt =
        zip::write::SimpleFileOptions::default().compression_method(zip::CompressionMethod::Stored); // 動畫已經壓縮過
    for s in &p.states {
        let Some(b) = source(&s.character, &s.key).read() else {
            continue;
        };
        let Some(k) = Kind::of(&b) else { continue };
        z.start_file(format!("{}.{}", s.key, k.ext()), opt)?;
        z.write_all(&b)?;
    }
    let mut states = p.states.clone();
    states.iter_mut().for_each(|s| s.character = GOKU.into()); // 匯入時會換成新人物
    let pack = Pack {
        name: p.name.clone(),
        away: Some(p.away),
        idle: Some(p.idle),
        done: Some(p.done),
        states,
    };
    z.start_file("pet.json", opt)?;
    z.write_all(&serde_json::to_vec_pretty(&pack)?)?;
    fs::write(out, z.finish()?.into_inner())
}

/// 刪掉匯入的人物；正在用的狀態改回悟空
pub fn remove(cfg: &mut Config, id: &str) {
    if !is_key(id) || BUILTIN.iter().any(|b| b.0 == id) {
        return;
    }
    for s in cfg
        .profiles
        .iter_mut()
        .flat_map(|p| &mut p.states)
        .filter(|s| s.character == id)
    {
        s.character = GOKU.into();
    }
    let _ = fs::remove_dir_all(home().join(id));
}

// ── 全部設定的備份 ────────────────────────────────

pub const PARTS: [&str; 5] = ["who", "say", "look", "ai", "misc"];

#[derive(Serialize, Deserialize)]
struct Manifest {
    format: String,
    app: String,
    os: String,
    parts: Vec<String>,
    config: Config,
}
const FORMAT: &str = "kintoun-backup-1";

/// 只帶走勾選的部分，其餘用預設值
fn take(from: &Config, parts: &[String], onto: &Config) -> Config {
    let has = |p: &str| parts.iter().any(|x| x == p);
    let mut c = onto.clone();
    if has("who") {
        c.profiles = from.profiles.clone();
        c.profile = from.profile.clone();
        if !has("say") {
            c.profiles
                .iter_mut()
                .flat_map(|p| &mut p.states)
                .for_each(|s| s.lines.clear());
        }
    } else if has("say") {
        // 只要台詞：照狀態對應到目前的設定檔
        for p in &mut c.profiles {
            let src = from
                .profiles
                .iter()
                .find(|x| x.name == p.name)
                .unwrap_or(from.active());
            for s in &mut p.states {
                if let Some(x) = src.state(&s.key) {
                    s.lines = x.lines.clone();
                }
            }
        }
    }
    if has("look") {
        (c.height, c.opacity, c.level) = (from.height, from.opacity, from.level);
        (c.auto_right, c.locked, c.click_through) =
            (from.auto_right, from.locked, from.click_through);
        c.origin = from.origin;
    }
    if has("ai") {
        (c.custom, c.next_id) = (from.custom.clone(), from.next_id);
        (c.tools, c.ai_on) = (from.tools, from.ai_on);
    }
    if has("misc") {
        (c.talk, c.kana, c.scale) = (from.talk, from.kana, from.scale);
        (c.lang, c.check_updates) = (from.lang.clone(), from.check_updates);
    }
    c
}

pub fn export_all(cfg: &Config, parts: &[String], out: &Path) -> std::io::Result<()> {
    let config = take(cfg, parts, &Config::default());
    let mut z = zip::ZipWriter::new(Cursor::new(Vec::new()));
    let opt = zip::write::SimpleFileOptions::default()
        .compression_method(zip::CompressionMethod::Deflated);
    let stored = opt.compression_method(zip::CompressionMethod::Stored);
    let m = Manifest {
        format: FORMAT.into(),
        app: env!("CARGO_PKG_VERSION").into(),
        os: if cfg!(windows) { "Windows" } else { "macOS" }.into(),
        parts: parts.to_vec(),
        config,
    };
    z.start_file("backup.json", opt)?;
    z.write_all(&serde_json::to_vec_pretty(&m)?)?;
    if parts.iter().any(|p| p == "who") {
        for c in list().into_iter().filter(|c| !c.builtin) {
            for e in fs::read_dir(home().join(&c.id))?.flatten() {
                z.start_file(
                    format!("characters/{}/{}", c.id, e.file_name().to_string_lossy()),
                    stored,
                )?;
                z.write_all(&fs::read(e.path())?)?;
            }
        }
    }
    fs::write(out, z.finish()?.into_inner())
}

/// 讀進記憶體、檢查過、還沒套用的備份
pub struct Backup {
    manifest: Manifest,
    /// 備份裡的人物：舊 id → （名稱, 動畫）
    characters: Vec<(String, String, Vec<Checked>)>,
}

impl Backup {
    pub fn open(p: &Path) -> Result<Backup, String> {
        const NOT: &str = "這不是桌面寵物的備份檔，或檔案已經損壞";
        let f = fs::File::open(p).map_err(|e| e.to_string())?;
        let mut z = zip::ZipArchive::new(f).map_err(|_| NOT.to_owned())?;
        if z.len() > 5000 {
            return Err(NOT.into());
        }
        let mut m = Vec::new();
        z.by_name("backup.json")
            .map_err(|_| NOT.to_owned())?
            .take(16 << 20)
            .read_to_end(&mut m)
            .map_err(|_| NOT.to_owned())?;
        let mut manifest: Manifest = serde_json::from_slice(&m).map_err(|_| NOT.to_owned())?;
        if !manifest.format.starts_with("kintoun-backup-") {
            return Err(NOT.into());
        }
        if manifest.format != FORMAT {
            return Err("這個備份來自比較新的版本，請先更新程式".into());
        }
        manifest.parts.retain(|p| PARTS.contains(&p.as_str()));
        manifest.config.sanitize();

        let mut found: BTreeMap<String, BTreeMap<String, Vec<u8>>> = BTreeMap::new();
        let mut total = 0u64;
        for i in 0..z.len() {
            let e = z.by_index(i).map_err(|_| NOT.to_owned())?;
            let name = e.name().to_owned();
            let mut it = name.split('/');
            let (Some("characters"), Some(id), Some(file), None) =
                (it.next(), it.next(), it.next(), it.next())
            else {
                continue;
            };
            let ok = is_key(id) && file.split('.').all(is_key) && !file.ends_with(".thumb.png");
            if !ok {
                continue;
            }
            let mut b = Vec::new();
            e.take(anim::MAX_BYTES + 1)
                .read_to_end(&mut b)
                .map_err(|_| NOT.to_owned())?;
            total += b.len() as u64;
            if total > 4 * MAX_TOTAL {
                return Err("解開後太大".into());
            }
            found
                .entry(id.to_owned())
                .or_default()
                .insert(file.to_owned(), b);
        }
        let mut characters = vec![];
        for (id, mut files) in found {
            let name = files
                .remove("character.json")
                .and_then(|b| serde_json::from_slice::<Character>(&b).ok())
                .map_or_else(
                    || id.clone(),
                    |c| {
                        c.name
                            .chars()
                            .filter(|c| !c.is_control())
                            .take(40)
                            .collect()
                    },
                );
            let mut clips = vec![];
            for (f, bytes) in files {
                let report = anim::check(&bytes);
                if !report.errors.is_empty() {
                    return Err(format!("{name}：{}", report.errors.join("；")));
                }
                let state = f.split('.').next().unwrap_or("idle").to_owned();
                let kind = Kind::of(&bytes).expect("check() 檢查過");
                clips.push(Checked {
                    state,
                    kind,
                    bytes,
                    report,
                });
            }
            if !clips.is_empty() {
                characters.push((id, name, clips));
            }
        }
        Ok(Backup {
            manifest,
            characters,
        })
    }

    pub fn parts(&self) -> &[String] {
        &self.manifest.parts
    }

    pub fn lines(&self) -> Vec<(bool, String)> {
        let m = &self.manifest;
        vec![
            (true, format!("備份檔完整，來自 {}，版本 {}", m.os, m.app)),
            (
                true,
                format!(
                    "包含 {} 個匯入的人物、{} 個設定檔",
                    self.characters.len(),
                    m.config.profiles.len()
                ),
            ),
        ]
    }

    /// 套用勾選的部分。AI 連動只帶入內容，開關一律先關，等使用者自己確認
    pub fn apply(self, now: &Config, parts: &[String]) -> Result<Config, String> {
        let parts: Vec<String> = parts
            .iter()
            .filter(|p| self.manifest.parts.contains(p))
            .cloned()
            .collect();
        let mut from = self.manifest.config;
        if parts.iter().any(|p| p == "who") {
            let mut map = BTreeMap::new();
            for (id, name, clips) in &self.characters {
                let c = save_character(name, clips).map_err(|e| format!("存不進去：{e}"))?;
                map.insert(id.clone(), c.id);
            }
            for s in from.profiles.iter_mut().flat_map(|p| &mut p.states) {
                if !BUILTIN.iter().any(|b| b.0 == s.character) {
                    s.character = map
                        .get(&s.character)
                        .cloned()
                        .unwrap_or_else(|| GOKU.into());
                }
            }
        }
        from.tools = now.tools;
        from.custom.iter_mut().for_each(|c| c.on = false);
        from.ai_on = now.ai_on;
        let mut c = take(&from, &parts, now);
        c.sanitize();
        Ok(c)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::anim::tests::sample_gif;
    use std::sync::{Mutex, MutexGuard};

    static LOCK: Mutex<()> = Mutex::new(());

    struct Temp(PathBuf, #[allow(dead_code)] MutexGuard<'static, ()>);
    impl Temp {
        fn new() -> Self {
            let g = LOCK.lock().unwrap_or_else(|e| e.into_inner());
            let d = std::env::temp_dir().join(format!("kintoun-lib-{}", std::process::id()));
            let _ = fs::remove_dir_all(&d);
            fs::create_dir_all(&d).unwrap();
            // SAFETY: 用到這個變數的測試都先拿到同一把鎖
            unsafe { std::env::set_var("KINTOUN_DIR", d.join("cfg")) };
            Temp(d, g)
        }
        fn zip(&self, files: &[(&str, &[u8])]) -> PathBuf {
            let p = self.0.join("a.zip");
            let mut z = zip::ZipWriter::new(fs::File::create(&p).unwrap());
            for (n, b) in files {
                z.start_file(*n, zip::write::SimpleFileOptions::default())
                    .unwrap();
                z.write_all(b).unwrap();
            }
            z.finish().unwrap();
            p
        }
    }
    impl Drop for Temp {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.0);
        }
    }

    #[test]
    fn pack_round_trip() {
        let t = Temp::new();
        let g = sample_gif(256, 20, 10, false);
        let z = t.zip(&[
            ("角色/idle.gif", &g),
            ("角色/working.gif", &g),
            ("__MACOSX/._idle.gif", b"x"),
        ]);
        let mut c = Config::default();
        let o = import_pack(&mut c, &z, &|s| s.into());
        assert!(o.ok, "{o:?}");
        assert_eq!((c.profiles.len(), c.profile.as_str()), (2, "a"));
        let id = c.active().states[0].character.clone();
        assert!(matches!(source(&id, "sleeping"), Source::File(p) if p.ends_with("idle.gif")));
        assert!(thumb(&id, "working").is_some());
        // 匯出再匯入，名稱不重複
        let out = t.0.join("out.zip");
        export_pack(c.active(), &out).unwrap();
        assert!(import_pack(&mut c, &out, &|s| s.into()).ok);
        assert_eq!(c.profile, "a 2");
        remove(&mut c, &id);
        assert_eq!(c.profiles[1].states[0].character, GOKU);
        assert_eq!(list().len(), 4);
    }

    #[test]
    fn one_bad_file_stops_the_whole_pack() {
        let t = Temp::new();
        let (good, bad) = (
            sample_gif(256, 20, 10, false),
            sample_gif(256, 20, 10, true),
        );
        let mut c = Config::default();
        let o = import_pack(
            &mut c,
            &t.zip(&[("idle.gif", &good), ("happy.gif", &bad)]),
            &|s| s.into(),
        );
        assert!(
            !o.ok && o.lines.iter().any(|l| l.1.contains("happy：沒有透明")),
            "{o:?}"
        );
        assert!(!import_pack(&mut c, &t.zip(&[("happy.gif", &good)]), &|s| s.into()).ok);
        assert!(
            !import_pack(
                &mut c,
                &t.zip(&[("idle.gif", &good), ("pet.json", b"{")]),
                &|s| s.into()
            )
            .ok
        );
        assert_eq!((c.clone(), list().len()), (Config::default(), 3));
    }

    #[test]
    fn zip_paths_cannot_escape() {
        let t = Temp::new();
        let g = sample_gif(256, 20, 10, false);
        let mut c = Config::default();
        let z = t.zip(&[
            ("../../evil.gif", &g),
            ("/etc/idle.gif", &g),
            ("..\\..\\happy.gif", &g),
        ]);
        import_pack(&mut c, &z, &|s| s.into());
        assert!(!t.0.join("evil.gif").exists() && !t.0.parent().unwrap().join("evil.gif").exists());
    }

    #[test]
    fn backup_restores_only_chosen_parts() {
        let t = Temp::new();
        let mut a = Config {
            height: 400,
            lang: "ja".into(),
            ..Config::default()
        };
        a.tools.claude = true;
        a.custom.push(crate::config::Custom {
            id: 3,
            name: "x".into(),
            on: true,
            relay: true,
            url: "http://localhost:1/v1".into(),
        });
        let g = t.0.join("me.gif");
        fs::write(&g, sample_gif(256, 20, 10, false)).unwrap();
        assert!(import_one(&mut a, "happy", &g).ok);
        a.sanitize();
        let f = t.0.join("b.petbackup");
        export_all(&a, &PARTS.map(String::from), &f).unwrap();

        let now = Config::default();
        let look = Backup::open(&f)
            .unwrap()
            .apply(&now, &["look".into()])
            .unwrap();
        assert_eq!(
            (look.height, look.lang.as_str(), look.custom.len()),
            (400, "sys", 0)
        );
        let all = Backup::open(&f)
            .unwrap()
            .apply(&now, &PARTS.map(String::from))
            .unwrap();
        assert_eq!(all.lang, "ja");
        assert!(
            !all.tools.claude && !all.custom[0].on,
            "AI 連動要等使用者確認"
        );
        let ch = &all.active().state("happy").unwrap().character;
        assert!(ch.starts_with("own-") && ch != &a.active().state("happy").unwrap().character);
        assert!(Backup::open(&g).is_err());
    }
}
