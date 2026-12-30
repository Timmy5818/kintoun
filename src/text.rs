//! 把台詞（Markdown＋假名）畫成一張圖，給對話泡泡用。規則與 app/lib/children.dart 的預覽一致：
//! 粗體、斜體、刪除線、行內程式碼、標題、清單、`{漢字|かんじ}`。
//!
//! 字型只在畫的時候打開，畫完就放掉，平常不佔記憶體。

use memmap2::Mmap;
use std::{fs::File, path::Path};
use swash::{
    FontRef,
    shape::{Direction, ShapeContext},
    text::Script,
    scale::{Render, ScaleContext, Source, StrikeWith, image::Content},
    zeno::{Angle, Format, Transform},
};

#[derive(Clone, Copy, PartialEq, Debug, Default)]
struct Style {
    bold: bool,
    italic: bool,
    strike: bool,
    code: bool,
}

#[derive(Clone, PartialEq, Debug)]
struct Item {
    base: Vec<(char, Style)>,
    /// 標在上面的假名
    ruby: String,
}

#[derive(Clone, PartialEq, Debug, Default)]
struct Para {
    heading: bool,
    bullet: bool,
    items: Vec<Item>,
}

fn inline(s: &str, kana: bool) -> Vec<Item> {
    let c: Vec<char> = s.chars().collect();
    let find = |from: usize, pat: &[char]| {
        (from..c.len().saturating_sub(pat.len() - 1)).find(|i| c[*i..].starts_with(pat))
    };
    let (mut out, mut st, mut i) = (Vec::new(), Style::default(), 0);
    let one = |ch, st| Item {
        base: vec![(ch, st)],
        ruby: String::new(),
    };
    while i < c.len() {
        let rest = &c[i..];
        if st.code {
            if c[i] == '`' {
                st.code = false;
            } else {
                out.push(one(c[i], st));
            }
            i += 1;
        } else if c[i] == '`' && find(i + 2, &['`']).is_some() {
            st.code = true;
            i += 1;
        } else if rest.starts_with(&['*', '*']) && (st.bold || find(i + 3, &['*', '*']).is_some()) {
            st.bold = !st.bold;
            i += 2;
        } else if rest.starts_with(&['~', '~']) && (st.strike || find(i + 3, &['~', '~']).is_some())
        {
            st.strike = !st.strike;
            i += 2;
        } else if c[i] == '*'
            && (st.italic || (rest.get(1) != Some(&' ') && find(i + 2, &['*']).is_some()))
        {
            st.italic = !st.italic;
            i += 1;
        } else if let Some((bar, end)) = (c[i] == '{').then(|| ruby_at(rest)).flatten() {
            let base = rest[1..bar].iter().map(|ch| (*ch, st)).collect();
            let ruby = if kana {
                rest[bar + 1..end].iter().collect()
            } else {
                String::new()
            };
            out.push(Item { base, ruby });
            i += end + 1;
        } else {
            out.push(one(c[i], st));
            i += 1;
        }
    }
    out
}

/// `{漢字|かんじ}` → 直線與右括號的位置
fn ruby_at(c: &[char]) -> Option<(usize, usize)> {
    let bar = c
        .iter()
        .skip(1)
        .position(|x| matches!(x, '{' | '}' | '|'))?
        + 1;
    let end = c
        .iter()
        .skip(bar + 1)
        .position(|x| matches!(x, '{' | '}' | '|'))?
        + bar
        + 1;
    (c[bar] == '|' && c[end] == '}' && bar > 1 && end > bar + 1).then_some((bar, end))
}

fn parse(text: &str, kana: bool) -> Vec<Para> {
    text.lines()
        .map(|l| {
            let head = ["# ", "## ", "### "].iter().find_map(|p| l.strip_prefix(p));
            let item = ["- ", "* "].iter().find_map(|p| l.strip_prefix(p));
            Para {
                heading: head.is_some(),
                bullet: head.is_none() && item.is_some(),
                items: inline(head.or(item).unwrap_or(l), kana),
            }
        })
        .collect()
}

/// 看得到的字數；格式符號和假名不算
pub fn visible_len(text: &str) -> usize {
    parse(text, false)
        .iter()
        .flat_map(|p| &p.items)
        .map(|i| i.base.len())
        .sum()
}

/// 可以顯示嗎。規則同 app/lib/children.dart 的 badLine()
pub fn showable(text: &str) -> bool {
    let link = text.contains("](");
    let table = text
        .lines()
        .any(|l| l.trim_start().starts_with('|') && l.matches('|').count() > 1);
    !text.trim().is_empty()
        && !link
        && !table
        && !text.to_ascii_lowercase().contains("<img")
        && visible_len(text) <= crate::config::MAX_CHARS
        && text.split('\n').count() <= 6
}

// ── 字型 ────────────────────────────────────────

type FontFile = (&'static str, usize);

#[cfg(target_os = "macos")]
mod files {
    use super::FontFile;
    const F: &str = "/System/Library/Fonts/";
    pub fn path(n: &str) -> std::path::PathBuf {
        std::path::Path::new(F).join(n)
    }
    const HEI: &[FontFile] = &[
        ("PingFang.ttc", 0),
        ("Hiragino Sans GB.ttc", 0),
        ("STHeiti Light.ttc", 0),
        ("ヒラギノ角ゴシック W3.ttc", 0),
        ("AppleSDGothicNeo.ttc", 0),
    ];
    const HEI_B: &[FontFile] = &[
        ("Hiragino Sans GB.ttc", 2),
        ("STHeiti Medium.ttc", 0),
        ("ヒラギノ角ゴシック W6.ttc", 0),
    ];
    pub fn family(key: &str, bold: bool) -> &'static [FontFile] {
        match (key, bold) {
            ("song", false) => &[
                ("Supplemental/Songti.ttc", 7),
                ("Supplemental/Songti.ttc", 6),
            ],
            ("song", true) => &[
                ("Supplemental/Songti.ttc", 2),
                ("Supplemental/Songti.ttc", 1),
            ],
            ("maru", _) => &[("ヒラギノ丸ゴ ProN W4.ttc", 0)],
            ("mono", false) => &[("Menlo.ttc", 0)],
            ("mono", true) => &[("Menlo.ttc", 1)],
            (_, true) => HEI_B,
            _ => HEI,
        }
    }
    /// 西里爾、希臘、有重音的拉丁字母：中文字型裡這些字是全形的，會一個字一格
    pub fn western(bold: bool) -> &'static [FontFile] {
        if bold { &[("Helvetica.ttc", 1)] } else { &[("Helvetica.ttc", 0)] }
    }
    /// 字母會連在一起、上下疊的文字（阿拉伯、天城、孟加拉、高棉、緬甸、泰文）
    pub const COMPLEX: &[FontFile] = &[
        ("GeezaPro.ttc", 0),
        ("Kohinoor.ttc", 0),
        ("KohinoorBangla.ttc", 0),
        ("Supplemental/Khmer Sangam MN.ttf", 0),
        ("NotoSansMyanmar.ttc", 0),
        ("ThonburiUI.ttc", 0),
        ("Supplemental/Myanmar Sangam MN.ttc", 0),
        ("Supplemental/Arial Unicode.ttf", 0),
    ];
    pub const EMOJI: &[FontFile] = &[
        ("Apple Color Emoji.ttc", 0),
        ("Supplemental/Arial Unicode.ttf", 0),
    ];
}

#[cfg(windows)]
mod files {
    use super::FontFile;
    pub fn path(n: &str) -> std::path::PathBuf {
        let root = std::env::var_os("WINDIR").unwrap_or_else(|| "C:\\Windows".into());
        std::path::Path::new(&root).join("Fonts").join(n)
    }
    const HEI: &[FontFile] = &[
        ("msjh.ttc", 1),
        ("msjh.ttc", 0),
        ("YuGothM.ttc", 1),
        ("msgothic.ttc", 0),
        ("msyh.ttc", 0),
        ("malgun.ttf", 0),
    ];
    const HEI_B: &[FontFile] = &[
        ("msjhbd.ttc", 1),
        ("msjhbd.ttc", 0),
        ("YuGothB.ttc", 1),
        ("msyhbd.ttc", 0),
        ("malgunbd.ttf", 0),
    ];
    pub fn family(key: &str, bold: bool) -> &'static [FontFile] {
        match (key, bold) {
            ("song", _) => &[("mingliu.ttc", 1), ("simsun.ttc", 0)],
            ("kai", _) => &[("kaiu.ttf", 0)],
            ("maru", true) => &[("YuGothB.ttc", 1), ("meiryob.ttc", 0)],
            ("maru", false) => &[("YuGothM.ttc", 1), ("meiryo.ttc", 0)],
            ("mono", false) => &[("consola.ttf", 0)],
            ("mono", true) => &[("consolab.ttf", 0)],
            (_, true) => HEI_B,
            _ => HEI,
        }
    }
    /// 西里爾、希臘、有重音的拉丁字母：中文字型裡這些字是全形的，會一個字一格
    pub fn western(bold: bool) -> &'static [FontFile] {
        if bold { &[("segoeuib.ttf", 0)] } else { &[("segoeui.ttf", 0)] }
    }
    /// 字母會連在一起、上下疊的文字（阿拉伯、天城、孟加拉、高棉、緬甸、泰文）
    pub const COMPLEX: &[FontFile] = &[
        ("segoeui.ttf", 0),
        ("Nirmala.ttc", 0),
        ("Nirmala.ttf", 0),
        ("LeelawUI.ttf", 0),
        ("mmrtext.ttf", 0),
    ];
    pub const EMOJI: &[FontFile] = &[("seguiemj.ttf", 0), ("seguisym.ttf", 0)];
}

enum Data {
    Map(Mmap),
    Built(&'static [u8]),
}

struct Face {
    data: Data,
    index: usize,
    /// 這個檔案本身就是粗體
    bold: bool,
}

impl Face {
    fn font(&self) -> Option<FontRef<'_>> {
        let b = match &self.data {
            Data::Map(m) => &m[..],
            Data::Built(b) => b,
        };
        FontRef::from_index(b, self.index)
    }
}

struct Fonts {
    key: String,
    /// （用途, 字型們）；用到才打開
    open: Vec<((u8, bool), Vec<Face>)>,
}

impl Fonts {
    fn open_list(list: &[FontFile], bold: bool) -> Vec<Face> {
        list.iter()
            .filter_map(|(n, index)| {
                let f = File::open(files::path(Path::new(n).to_str()?)).ok()?;
                // SAFETY: 系統字型檔，畫的短短時間內不會被改動
                let m = unsafe { Mmap::map(&f) }.ok()?;
                let face = Face {
                    data: Data::Map(m),
                    index: *index,
                    bold,
                };
                face.font().is_some().then_some(face)
            })
            .collect()
    }

    fn group(&mut self, kind: u8, bold: bool) -> usize {
        if let Some(i) = self.open.iter().position(|(k, _)| *k == (kind, bold)) {
            return i;
        }
        let faces = match kind {
            0 => Self::open_list(files::family(&self.key, bold), bold),
            1 => Self::open_list(files::family("mono", bold), bold),
            2 => Self::open_list(files::family("", bold), bold),
            3 => Self::open_list(files::EMOJI, false),
            5 => Self::open_list(files::western(bold), bold),
            6 => Self::open_list(files::COMPLEX, false),
            // 系統字型真的缺字時，內建台詞用的字還在
            _ => [
                &include_bytes!("../assets/font/NotoSansJP-subset.ttf")[..],
                &include_bytes!("../assets/font/NotoSansTC-subset.ttf")[..],
            ]
            .map(|b| Face {
                data: Data::Built(b),
                index: 0,
                bold: false,
            })
            .into(),
        };
        self.open.push(((kind, bold), faces));
        self.open.len() - 1
    }

    /// 找有這個字的字型：（群組, 第幾個, 字形編號）
    fn find(&mut self, ch: char, st: Style) -> Option<(usize, usize, u16)> {
        let order: &[(u8, bool)] = match (st.code, st.bold) {
            (true, b) => &[(1, b), (0, b), (2, b), (2, false), (3, false), (4, false)],
            (false, true) => &[
                (0, true),
                (0, false),
                (2, true),
                (2, false),
                (3, false),
                (4, false),
            ],
            _ => &[(0, false), (2, false), (3, false), (4, false)],
        };
        let western = !st.code && matches!(ch as u32, 0x00C0..=0x052F | 0x1E00..=0x1EFF);
        let first: &[(u8, bool)] = if western { &[(5, st.bold)] } else { &[] };
        for (kind, bold) in first.iter().chain(order).copied() {
            let g = self.group(kind, bold);
            for (i, f) in self.open[g].1.iter().enumerate() {
                let id = f.font().map_or(0, |f| f.charmap().map(ch));
                if id != 0 {
                    return Some((g, i, id));
                }
            }
        }
        None
    }
}

// ── 連在一起的文字 ────────────────────────────────

/// 這個字屬於哪種「不能一個字一個字畫」的文字
fn complex(c: char) -> Option<Script> {
    Some(match c as u32 {
        0x0600..=0x06FF | 0x0750..=0x077F | 0x08A0..=0x08FF | 0xFB50..=0xFDFF | 0xFE70..=0xFEFE => Script::Arabic,
        0x0900..=0x0963 | 0x0966..=0x097F => Script::Devanagari,
        0x0964 | 0x0965 | 0x0980..=0x09FF => Script::Bengali,
        0x1000..=0x109F => Script::Myanmar,
        0x1780..=0x17FF => Script::Khmer,
        0x0E00..=0x0E7F => Script::Thai,
        _ => return None,
    })
}

/// 阿拉伯文、波斯文自己的數字：在由右到左的句子裡，數字還是由左到右
fn arabic_digit(c: char) -> bool {
    matches!(c, '\u{0660}'..='\u{0669}' | '\u{06F0}'..='\u{06F9}')
}

fn rtl(c: char) -> bool {
    complex(c) == Some(Script::Arabic)
}

/// 一行裡不能再拆的一小塊：一個字，或一個阿拉伯文的詞
struct Unit {
    glyphs: Vec<Glyph>,
    /// 括號：放在由右到左的地方要左右相反
    flip: Option<Vec<Glyph>>,
    w: f32,
    ruby: bool,
    /// Some(true)＝由右到左；None＝空白和標點，跟著旁邊的走
    rtl: Option<bool>,
    /// 不能放在一行的開頭
    stay: bool,
    /// 用空白隔開的詞的一部分（拉丁、西里爾、韓文…）：換行時整個詞一起搬
    word: bool,
}

/// 整個詞交給字型排：連字、母音符號的位置都在字型裡。
/// 阿拉伯、印地、孟加拉文以詞為單位換行；高棉、緬甸、泰文詞之間沒有空白，每個音節都可以換行
fn shape(fonts: &mut Fonts, ctx: &mut ShapeContext, word: &str, script: Script, st: Style, size: f32) -> Option<Vec<Unit>> {
    let g = fonts.group(6, false);
    let i = fonts.open[g].1.iter().position(|f| {
        f.font().is_some_and(|f| word.chars().all(|c| matches!(c, '\u{200c}' | '\u{200d}') || f.charmap().map(c) != 0))
    })?;
    let right = script == Script::Arabic && !word.chars().all(arabic_digit);
    let mut shaper = ctx
        .builder(fonts.open[g].1[i].font()?)
        .script(script)
        .direction(if right { Direction::RightToLeft } else { Direction::LeftToRight })
        .size(size)
        .build();
    shaper.add_str(word);
    let mut out: Vec<Unit> = vec![];
    shaper.shape_with(|c| {
        let mut w = 0.0;
        let glyphs = c
            .glyphs
            .iter()
            .map(|x| {
                let g = Glyph { x: w + x.x, up: x.y, size, at: Some((g, i, x.id)), st, adv: x.advance };
                w += x.advance;
                g
            })
            .collect();
        out.push(Unit { glyphs, flip: None, w, ruby: false, rtl: Some(right), stay: false, word: false });
    });
    if matches!(script, Script::Khmer | Script::Myanmar | Script::Thai) {
        return Some(out);
    }
    // 併成一塊；由右到左的，先讀到的在右邊
    if right {
        out.reverse();
    }
    let mut one = Unit { glyphs: vec![], flip: None, w: 0.0, ruby: false, rtl: Some(right), stay: false, word: false };
    for u in out {
        one.glyphs.extend(u.glyphs.into_iter().map(|g| Glyph { x: g.x + one.w, ..g }));
        one.w += u.w;
    }
    Some(vec![one])
}

/// 一行裡由左到右的順序。`right`＝這一段是由右到左的
fn visual(units: Vec<Unit>, right: bool) -> Vec<Unit> {
    if !right && units.iter().all(|u| u.rtl != Some(true)) {
        return units;
    }
    // 空白和標點：兩邊同方向就跟著，不同就照整段的方向
    let near = |i: usize, back: bool| {
        let v = if back { units[..i].iter().rev().find_map(|u| u.rtl) } else { units[i..].iter().find_map(|u| u.rtl) };
        v.unwrap_or(right)
    };
    let dirs: Vec<bool> = (0..units.len()).map(|i| if near(i, true) == near(i, false) || units[i].rtl.is_some() { near(i, false) } else { right }).collect();
    let mut runs: Vec<(bool, Vec<Unit>)> = vec![];
    for (u, d) in units.into_iter().zip(dirs) {
        match runs.last_mut().filter(|r| r.0 == d) {
            Some(r) => r.1.push(u),
            None => runs.push((d, vec![u])),
        }
    }
    for r in runs.iter_mut().filter(|r| r.0) {
        r.1.reverse();
        for u in &mut r.1 {
            if let Some(g) = u.flip.take() {
                u.glyphs = g;
            }
        }
    }
    if right {
        runs.reverse();
    }
    runs.into_iter().flat_map(|r| r.1).collect()
}

// ── 排版 ────────────────────────────────────────

/// 畫好的文字：BGRA，顏色已乘上透明度
pub struct Picture {
    pub w: usize,
    pub h: usize,
    pub px: Vec<u8>,
}

struct Glyph {
    x: f32,
    /// 相對於基線往上的距離
    up: f32,
    size: f32,
    at: Option<(usize, usize, u16)>,
    st: Style,
    adv: f32,
}

#[derive(Default)]
struct Row {
    glyphs: Vec<Glyph>,
    w: f32,
    size: f32,
    ruby: bool,
    left: bool,
}

const RUBY: f32 = 0.5;

fn advance(
    fonts: &mut Fonts,
    ch: char,
    st: Style,
    size: f32,
) -> (Option<(usize, usize, u16)>, f32) {
    let at = fonts.find(ch, st);
    let adv = at.and_then(|(g, i, id)| {
        let f = fonts.open[g].1[i].font()?;
        Some(f.glyph_metrics(&[]).scale(size).advance_width(id))
    });
    (
        at,
        adv.unwrap_or(if ch.is_ascii() { size * 0.3 } else { size }),
    )
}

/// 這些字不能放在一行的開頭
fn no_start(c: char) -> bool {
    "、。，．！？：；）」』】》〉・ーぁぃぅぇぉっゃゅょァィゥェォッャュョ…,.!?:;)]}".contains(c)
}

fn mirror(c: char) -> Option<char> {
    Some(match c {
        '(' => ')',
        ')' => '(',
        '[' => ']',
        ']' => '[',
        '«' => '»',
        '»' => '«',
        _ => return None,
    })
}

/// 一個字（或標了假名的詞）排成一塊
fn unit(fonts: &mut Fonts, it: &Item, heading: bool, size: f32) -> Unit {
    let bold = |st: Style| Style { bold: st.bold || heading, ..st };
    let gs: Vec<_> = it
        .base
        .iter()
        .map(|(c, st)| (bold(*st), advance(fonts, *c, bold(*st), size)))
        .collect();
    let base_w: f32 = gs.iter().map(|g| g.1.1).sum();
    let rs: Vec<_> = it
        .ruby
        .chars()
        .map(|c| advance(fonts, c, Style::default(), size * RUBY))
        .collect();
    let ruby_w: f32 = rs.iter().map(|r| r.1).sum();
    let w = base_w.max(ruby_w);
    let mut glyphs = vec![];
    let mut x = (w - base_w) / 2.0;
    for (st, (at, adv)) in gs {
        glyphs.push(Glyph { x, up: 0.0, size, at, st, adv });
        x += adv;
    }
    let mut x = (w - ruby_w) / 2.0;
    let ruby = !rs.is_empty();
    for (at, adv) in rs {
        glyphs.push(Glyph { x, up: size * 0.95, size: size * RUBY, at, st: Style::default(), adv });
        x += adv;
    }
    let first = it.base.first().map_or(' ', |b| b.0);
    let flip = mirror(first).filter(|_| it.base.len() == 1).map(|c| {
        let st = bold(it.base[0].1);
        let (at, adv) = advance(fonts, c, st, size);
        vec![Glyph { x: 0.0, up: 0.0, size, at, st, adv }]
    });
    Unit {
        glyphs,
        flip,
        w,
        ruby,
        rtl: first.is_alphanumeric().then_some(false),
        stay: no_start(first) || first == ' ',
        word: it.ruby.is_empty() && it.base.len() == 1 && in_word(first),
    }
}

/// 詞之間用空白分開的文字。中日文、泰文本來就可以在任何字之間換行
fn in_word(c: char) -> bool {
    let anywhere = matches!(c as u32, 0x0E00..=0x0E7F | 0x2E80..=0x9FFF | 0xF900..=0xFAFF | 0xFF00..=0xFFEF | 0x20000..);
    (c.is_alphanumeric() && !anywhere) || matches!(c, '\'' | '’' | '-')
}

fn layout(fonts: &mut Fonts, paras: &[Para], size: f32, max_w: f32) -> Vec<Row> {
    let mut rows = Vec::new();
    let mut ctx = ShapeContext::new();
    for p in paras {
        let size = if p.heading { size * 1.25 } else { size };
        let indent = if p.bullet { size * 1.1 } else { 0.0 };
        // 第一個有方向的字決定整段的方向
        let right = p.items.iter().flat_map(|i| &i.base).map(|b| b.0).find(|c| c.is_alphabetic()).is_some_and(rtl);
        let mut units = vec![];
        let mut i = 0;
        while i < p.items.len() {
            let head = p.items[i].base.first().filter(|_| p.items[i].ruby.is_empty()).copied();
            if let Some((c, st)) = head
                && let Some(script) = complex(c)
            {
                let word: String = p.items[i..]
                    .iter()
                    .map_while(|it| it.base.first().filter(|b| it.ruby.is_empty() && b.1 == st))
                    .map_while(|b| (complex(b.0) == Some(script) && arabic_digit(b.0) == arabic_digit(c) || matches!(b.0, '\u{200c}' | '\u{200d}')).then_some(b.0))
                    .collect();
                let bold = Style { bold: st.bold || p.heading, ..st };
                if let Some(u) = shape(fonts, &mut ctx, &word, script, bold, size) {
                    units.extend(u);
                    i += word.chars().count();
                    continue;
                }
            }
            units.push(unit(fonts, &p.items[i], p.heading, size));
            i += 1;
        }
        let mut lines: Vec<(f32, Vec<Unit>)> = vec![(indent, vec![])];
        for u in units {
            let full = lines.last().is_some_and(|(w, l)| w + u.w > max_w && !l.is_empty() && !(u.stay && w + u.w < max_w * 1.1));
            if full {
                // 詞換到下一行時整個詞一起搬；整行都是同一個詞才從中間斷
                let mut tail = vec![];
                if u.word
                    && let Some((w, l)) = lines.last_mut()
                    && let Some(sp) = l.iter().rposition(|x| !x.word)
                    && sp + 1 < l.len()
                {
                    tail = l.split_off(sp + 1);
                    *w -= tail.iter().map(|x| x.w).sum::<f32>();
                }
                let w = indent + tail.iter().map(|x| x.w).sum::<f32>();
                lines.push((w, tail));
            }
            if let Some((w, l)) = lines.last_mut() {
                *w += u.w;
                l.push(u);
            }
        }
        for (n, (w, l)) in lines.into_iter().enumerate() {
            let mut row = Row { w, size, left: p.bullet, ..Row::default() };
            if p.bullet && n == 0 {
                let (at, adv) = advance(fonts, '•', Style::default(), size);
                row.glyphs.push(Glyph { x: size * 0.2, up: 0.0, size, at, st: Style::default(), adv });
            }
            let mut x = indent;
            for u in visual(l, right) {
                row.ruby |= u.ruby;
                row.glyphs.extend(u.glyphs.into_iter().map(|g| Glyph { x: g.x + x, ..g }));
                x += u.w;
            }
            rows.push(row);
        }
    }
    rows
}

impl Picture {
    fn blend(&mut self, x: i32, y: i32, bgr: [u8; 3], a: u32) {
        if x < 0 || y < 0 || x >= self.w as i32 || y >= self.h as i32 || a == 0 {
            return;
        }
        let i = (y as usize * self.w + x as usize) * 4;
        for (k, v) in [bgr[0], bgr[1], bgr[2], 255].into_iter().enumerate() {
            let d = self.px[i + k] as u32;
            self.px[i + k] = ((v as u32 * a + d * (255 - a) + 127) / 255) as u8;
        }
    }
    fn rect(&mut self, x: f32, y: f32, w: f32, h: f32, bgr: [u8; 3], a: u32) {
        for py in y.round() as i32..(y + h).round().max(y.round() + 1.0) as i32 {
            for px in x.round() as i32..(x + w).round() as i32 {
                self.blend(px, py, bgr, a);
            }
        }
    }
}

fn color(hex: &str) -> [u8; 3] {
    let v = u32::from_str_radix(hex.trim_start_matches('#'), 16).unwrap_or(0x1a1a1a);
    [v as u8, (v >> 8) as u8, (v >> 16) as u8]
}

/// 這個字色放在深色泡泡上會不會看不清楚（亮度低於一半）
pub fn dark(hex: &str) -> bool {
    let [b, g, r] = color(hex);
    (0.299 * r as f32 + 0.587 * g as f32 + 0.114 * b as f32) < 128.0
}

/// `k` = 每個設計單位的像素數；`max_w` = 文字最寬多少（設計單位）
pub fn draw(line: &crate::config::Line, kana: bool, k: f32, max_w: f32) -> Picture {
    let mut fonts = Fonts {
        key: line.font.clone(),
        open: vec![],
    };
    let rows = layout(
        &mut fonts,
        &parse(&line.text, kana),
        line.size as f32 * k,
        max_w * k,
    );
    let row_h = |r: &Row| r.size * (1.45 + if r.ruby { 0.42 } else { 0.0 });
    let w = rows.iter().map(|r| r.w).fold(1.0, f32::max).ceil() + 2.0;
    let h = rows.iter().map(row_h).sum::<f32>().ceil().max(1.0);
    let mut pic = Picture {
        w: w as usize,
        h: h as usize,
        px: vec![0; w as usize * h as usize * 4],
    };
    let ink = color(&line.color);
    let mut ctx = ScaleContext::new();
    let mut y = 0.0;
    for r in &rows {
        let h = row_h(r);
        let base = y + h - r.size * 0.40;
        let x0 = if r.left { 0.0 } else { (w - r.w) / 2.0 };
        y += h;
        for g in &r.glyphs {
            let (gx, gy) = (x0 + g.x, base - g.up);
            if g.st.code {
                pic.rect(gx, gy - g.size * 0.95, g.adv, g.size * 1.25, [0, 0, 0], 18);
            }
            let Some((grp, i, id)) = g.at else { continue };
            let face = &fonts.open[grp].1[i];
            let Some(font) = face.font() else { continue };
            let mut scaler = ctx.builder(font).size(g.size).hint(false).build();
            let sources = [
                Source::ColorOutline(0),
                Source::ColorBitmap(StrikeWith::BestFit),
                Source::Outline,
            ];
            let mut render = Render::new(&sources);
            render.format(Format::Alpha);
            render.offset(swash::zeno::Vector::new(gx.fract(), 0.0));
            if g.st.bold && !face.bold {
                render.embolden(g.size * 0.035);
            }
            if g.st.italic {
                render.transform(Some(Transform::skew(
                    Angle::from_degrees(13.0),
                    Angle::ZERO,
                )));
            }
            let Some(img) = render.render(&mut scaler, id) else {
                continue;
            };
            let (l, t) = (
                gx.floor() as i32 + img.placement.left,
                gy.round() as i32 - img.placement.top,
            );
            let iw = img.placement.width as usize;
            for row in 0..img.placement.height as usize {
                for col in 0..iw {
                    let (px, py) = (l + col as i32, t + row as i32);
                    match img.content {
                        Content::Color => {
                            let p = &img.data[(row * iw + col) * 4..][..4];
                            pic.blend(px, py, [p[2], p[1], p[0]], p[3] as u32);
                        }
                        _ => pic.blend(px, py, ink, img.data[row * iw + col] as u32),
                    }
                }
            }
            if g.st.strike {
                pic.rect(
                    gx,
                    gy - g.size * 0.34,
                    g.adv,
                    (g.size * 0.07).max(1.0),
                    ink,
                    255,
                );
            }
        }
    }
    pic
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::config::{Config, Line};

    fn plain(s: &str) -> String {
        parse(s, false)
            .iter()
            .flat_map(|p| &p.items)
            .flat_map(|i| &i.base)
            .map(|b| b.0)
            .collect()
    }

    #[test]
    fn markdown() {
        assert_eq!(plain("a **b** *c* ~~d~~ `e*f*`"), "a b c d e*f*");
        assert_eq!(plain("2 * 3 = 6 {a} {|x} 5*"), "2 * 3 = 6 {a} {|x} 5*");
        assert_eq!(plain("{悟空|ごくう}だ"), "悟空だ");
        assert_eq!(visible_len("# {悟空|ごくう}\n- **好**"), 3);
        let p = parse("# 標題\n- 清單\n{強|つよ}い", true);
        assert!(p[0].heading && p[1].bullet && p[2].items[0].ruby == "つよ");
        assert!(parse("{強|つよ}い", false)[0].items[0].ruby.is_empty());
    }

    #[test]
    fn wraps_whole_words() {
        let mut fonts = Fonts { key: String::new(), open: vec![] };
        let rows = layout(&mut fonts, &parse("Ich will gegen jemand noch Stärkeren kämpfen!", false), 13.0, 150.0);
        let n: Vec<usize> = rows.iter().map(|r| r.glyphs.len()).collect();
        // 每一行都在空白後面斷，最後一行是完整的「kämpfen!」或更多
        assert!(rows.len() >= 2, "{n:?}");
        let mut fonts = Fonts { key: String::new(), open: vec![] };
        let last = layout(&mut fonts, &parse("aaaa bbbbbbbb", false), 13.0, 75.0);
        assert_eq!(last.iter().map(|r| r.glyphs.len()).collect::<Vec<_>>(), [5, 8]);
        // 中文照舊一個字一個字換行
        let mut fonts = Fonts { key: String::new(), open: vec![] };
        let zh = layout(&mut fonts, &parse("好想跟更強的傢伙打一場", false), 13.0, 40.0);
        assert!(zh.iter().all(|r| r.glyphs.len() <= 3));
    }

    #[test]
    fn joined_scripts() {
        let line = |t: &str| Line { text: t.into(), font: String::new(), size: 30, color: "#000000".into() };
        let words = ["ทีนี้เอาจริงแล้วนะ!", "이제부터 진심으로 간다!", "حان وقت (Claude (beta) Code) ۲۰۲۶ الجد (3 مرات)!", "اب سنجیدہ ہونے کا وقت ہے!", "अब गंभीर होने का समय है!", "এবার মন দিয়ে কাজ!", "ដល់ពេលយកចិត្តទុកដាក់ហើយ!", "အလုပ်လုပ်ချိန်ရောက်ပြီ!"];
        for (i, w) in words.iter().enumerate() {
            let p = draw(&line(w), false, 2.0, 300.0);
            // KINTOUN_TEXT_OUT=資料夾：存成圖用眼睛看
            if let Ok(d) = std::env::var("KINTOUN_TEXT_OUT") {
                let g: Vec<u8> = p.px.as_chunks::<4>().0.iter().map(|c| 255 - c[3]).collect();
                let mut e = png::Encoder::new(std::fs::File::create(format!("{d}/{i}.png")).unwrap(), p.w as u32, p.h as u32);
                e.set_color(png::ColorType::Grayscale);
                e.write_header().unwrap().write_image_data(&g).unwrap();
            }
            assert!(p.px.as_chunks::<4>().0.iter().filter(|c| c[3] > 128).count() > 500, "{w}");
        }
        // 由右到左：先讀到的在右邊；裡面的數字還是由左到右
        let u = |rtl, w| Unit { glyphs: vec![], flip: None, w, ruby: false, rtl, stay: false, word: false };
        let v = visual(vec![u(Some(true), 1.0), u(None, 2.0), u(Some(false), 3.0), u(Some(false), 4.0), u(None, 5.0)], true);
        assert_eq!(v.iter().map(|u| u.w).collect::<Vec<_>>(), [5.0, 3.0, 4.0, 2.0, 1.0]);
    }

    #[test]
    fn rejects_unsupported() {
        for t in [
            "",
            "  \n",
            "![a](b)",
            "[a](b)",
            "|a|b|",
            "<img src=x>",
            "1\n2\n3\n4\n5\n6\n7",
        ] {
            assert!(!showable(t), "{t}");
        }
        assert!(!showable(&"字".repeat(121)) && showable(&"字".repeat(120)));
        for s in &Config::default().profiles[0].states {
            assert!(s.lines.iter().all(|l| showable(&l.text)));
        }
    }

    #[test]
    fn draws_inside_the_picture() {
        for font in ["", "song", "kai", "maru", "mono"] {
            let line = Line {
                text: "# 標題 Hi\n{戦|たたか}いてえ！*斜* **粗** ~~刪~~ `x`\n- 很長很長很長很長很長很長很長很長很長很長很長很長 😀".into(),
                font: font.into(),
                size: 20,
                color: "#ff0000".into(),
            };
            let p = draw(&line, true, 2.0, 296.0);
            assert!(p.w as f32 <= 296.0 * 2.0 * 1.1 + 4.0, "{}", p.w);
            assert!(
                p.px.as_chunks::<4>()
                    .0
                    .iter()
                    .filter(|c| c[3] > 128)
                    .count()
                    > 500
            );
        }
    }
}
