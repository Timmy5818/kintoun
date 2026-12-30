//! 設定視窗的螢幕縮圖要用的資料：每個螢幕的名稱、比例，以及目前的桌布。只讀取，不會改動。

use serde::Serialize;
#[cfg(any(windows, test))]
use std::{fs, path::Path};

#[derive(Serialize)]
pub struct Info {
    name: String,
    w: f64,
    h: f64,
}

/// 桌布檔案太大就不顯示，改用底色
#[cfg(any(windows, test))]
const MAX_BYTES: u64 = 80 * 1024 * 1024;

/// 依檔案內容判斷格式；Windows 的桌布暫存檔沒有副檔名
#[cfg(any(windows, test))]
fn kind(b: &[u8]) -> Option<&'static str> {
    match b {
        [0xFF, 0xD8, 0xFF, ..] => Some("image/jpeg"),
        [0x89, b'P', b'N', b'G', ..] => Some("image/png"),
        [b'B', b'M', ..] => Some("image/bmp"),
        [b'G', b'I', b'F', b'8', ..] => Some("image/gif"),
        [
            b'R',
            b'I',
            b'F',
            b'F',
            _,
            _,
            _,
            _,
            b'W',
            b'E',
            b'B',
            b'P',
            ..,
        ] => Some("image/webp"),
        [b'I', b'I', 0x2A, 0, ..] | [b'M', b'M', 0, 0x2A, ..] => Some("image/tiff"),
        [_, _, _, _, b'f', b't', b'y', b'p', b'h', b'e', ..]
        | [_, _, _, _, b'f', b't', b'y', b'p', b'm', b'i', ..] => Some("image/heic"),
        _ => None,
    }
}

#[cfg(any(windows, test))]
fn read(p: &Path) -> Option<(&'static str, Vec<u8>)> {
    if fs::metadata(p).ok()?.len() > MAX_BYTES {
        return None;
    }
    let b = fs::read(p).ok()?;
    Some((kind(&b)?, b))
}

#[cfg(target_os = "macos")]
mod os {
    use super::Info;
    use objc2::{AnyThread, MainThreadMarker, runtime::AnyObject};
    use objc2_app_kit::{NSBitmapImageFileType, NSBitmapImageRep, NSScreen};
    use objc2_core_foundation::{CFRetained, CGPoint, CGRect, CGSize};
    use objc2_core_graphics::{CGImage, CGWindowListCopyWindowInfo, CGWindowListOption};
    use objc2_foundation::{NSArray, NSDictionary, NSNumber, NSString};
    use std::{
        ffi::{c_char, c_void},
        ptr::NonNull,
    };

    pub fn screens() -> Vec<Info> {
        let Some(mtm) = MainThreadMarker::new() else {
            return vec![];
        };
        NSScreen::screens(mtm)
            .iter()
            .map(|s| {
                let f = s.frame().size;
                Info {
                    name: s.localizedName().to_string(),
                    w: f.width,
                    h: f.height,
                }
            })
            .collect()
    }

    /// 直接拍桌布那一層。桌布可能是輪播、動態或影片，系統只告訴我們資料夾，讀檔案不可靠。
    /// 沒有「螢幕錄製」權限時，macOS 仍然允許拍桌布，其他視窗一律拿不到。
    pub fn capture(i: usize) -> Option<Vec<u8>> {
        let mtm = MainThreadMarker::new()?;
        let all = NSScreen::screens(mtm);
        let top = all.firstObject()?.frame().size.height;
        let f = all.iter().nth(i)?.frame();
        let (x, y) = (f.origin.x, top - f.origin.y - f.size.height);

        let list = CGWindowListCopyWindowInfo(CGWindowListOption::OptionOnScreenOnly, 0)?;
        // SAFETY: 這個函式的回傳值就是「字典的陣列」，CFArray 與 NSArray 可以互換
        let list: &NSArray<NSDictionary<NSString, AnyObject>> =
            unsafe { &*(&raw const *list).cast() };
        let id = list.iter().find_map(|w| {
            let text = |k| {
                w.objectForKey(&NSString::from_str(k))?
                    .downcast::<NSString>()
                    .ok()
            };
            let num = |d: &NSDictionary<NSString, AnyObject>, k| {
                Some(
                    d.objectForKey(&NSString::from_str(k))?
                        .downcast::<NSNumber>()
                        .ok()?
                        .doubleValue(),
                )
            };
            if !text("kCGWindowName")?.to_string().starts_with("Wallpaper") {
                return None;
            }
            let b = w.objectForKey(&NSString::from_str("kCGWindowBounds"))?;
            // SAFETY: kCGWindowBounds 一定是以字串為鍵的字典
            let b: &NSDictionary<NSString, AnyObject> = unsafe { &*(&raw const *b).cast() };
            let here = num(b, "X")? == x && num(b, "Y")? == y && num(b, "Width")? == f.size.width;
            here.then(|| num(&w, "kCGWindowNumber")).flatten()
        })? as u32;

        // 新版 SDK 已經不列出這個函式，用查表的方式呼叫；哪天真的沒了就改用底色
        type Capture = unsafe extern "C" fn(CGRect, u32, u32, u32) -> *mut CGImage;
        unsafe extern "C" {
            fn dlsym(handle: *mut c_void, name: *const c_char) -> *mut c_void;
        }
        const RTLD_DEFAULT: *mut c_void = -2isize as *mut c_void;
        // SAFETY: 名稱是 C 字串；找到時型別就是 Capture，回傳的圖片由我們負責釋放
        let image = unsafe {
            let p = dlsym(RTLD_DEFAULT, c"CGWindowListCreateImage".as_ptr());
            if p.is_null() {
                return None;
            }
            let null = CGRect {
                origin: CGPoint {
                    x: f64::INFINITY,
                    y: f64::INFINITY,
                },
                size: CGSize {
                    width: 0.0,
                    height: 0.0,
                },
            };
            let shot = std::mem::transmute::<*mut c_void, Capture>(p);
            CFRetained::from_raw(NonNull::new(shot(null, 1 << 3, id, 1 | 1 << 4))?)
        };
        let rep = NSBitmapImageRep::initWithCGImage(NSBitmapImageRep::alloc(), &image);
        // SAFETY: 空的屬性字典是合法的
        let jpeg = unsafe {
            rep.representationUsingType_properties(
                NSBitmapImageFileType::JPEG,
                &NSDictionary::new(),
            )
        };
        Some(jpeg?.to_vec())
    }
}

#[cfg(windows)]
mod os {
    use super::Info;
    use std::{path::PathBuf, ptr};
    use windows_sys::Win32::{
        Foundation::{LPARAM, RECT},
        Graphics::Gdi::{EnumDisplayMonitors, GetMonitorInfoW, HDC, HMONITOR, MONITORINFO},
        UI::WindowsAndMessaging::{SPI_GETDESKWALLPAPER, SystemParametersInfoW},
    };

    unsafe extern "system" fn add(m: HMONITOR, _: HDC, _: *mut RECT, out: LPARAM) -> i32 {
        // SAFETY: out 是 screens() 裡的 Vec，列舉期間一直有效
        let list = unsafe { &mut *(out as *mut Vec<(bool, Info)>) };
        let mut mi = MONITORINFO {
            cbSize: size_of::<MONITORINFO>() as u32,
            ..Default::default()
        };
        // SAFETY: 指向本地變數
        if unsafe { GetMonitorInfoW(m, &mut mi) } != 0 {
            let r = mi.rcMonitor;
            let (w, h) = ((r.right - r.left) as f64, (r.bottom - r.top) as f64);
            list.push((
                mi.dwFlags & 1 != 0,
                Info {
                    name: String::new(),
                    w,
                    h,
                },
            ));
        }
        1
    }

    pub fn screens() -> Vec<Info> {
        let mut v: Vec<(bool, Info)> = Vec::new();
        // SAFETY: 回呼只在這個呼叫期間使用 v
        unsafe {
            EnumDisplayMonitors(
                ptr::null_mut(),
                ptr::null(),
                Some(add),
                &raw mut v as LPARAM,
            )
        };
        v.sort_by_key(|(main, _)| !main); // 主螢幕放第一個
        v.into_iter()
            .enumerate()
            .map(|(i, (main, s))| Info {
                name: if main {
                    "主螢幕".into()
                } else {
                    format!("螢幕 {}", i + 1)
                },
                ..s
            })
            .collect()
    }

    pub fn paths(i: usize) -> Vec<PathBuf> {
        let mut v = Vec::new();
        let themes = dirs::config_dir().map(|d| d.join("Microsoft/Windows/Themes"));
        if let (true, Some(t)) = (i > 0, &themes) {
            v.push(t.join(format!("Transcoded_{i:03}")));
        }
        let mut buf = [0u16; 1024];
        // SAFETY: 長度與緩衝區一致
        let ok = unsafe {
            SystemParametersInfoW(
                SPI_GETDESKWALLPAPER,
                buf.len() as u32,
                buf.as_mut_ptr().cast(),
                0,
            )
        };
        let n = buf.iter().position(|c| *c == 0).unwrap_or(0);
        if ok != 0 && n > 0 {
            v.push(String::from_utf16_lossy(&buf[..n]).into());
        }
        v.extend(themes.map(|t| t.join("TranscodedWallpaper")));
        v
    }
}

pub use os::screens;

#[cfg(target_os = "macos")]
pub fn image(screen: usize) -> Option<(&'static str, Vec<u8>)> {
    // 開發用：KINTOUN_WALLPAPER=off 時不拍桌面（做 README 截圖時不會拍到自己的桌面）
    if std::env::var_os("KINTOUN_WALLPAPER").is_some_and(|v| v == "off") {
        return None;
    }
    os::capture(screen).map(|b| ("image/jpeg", b))
}

#[cfg(windows)]
pub fn image(screen: usize) -> Option<(&'static str, Vec<u8>)> {
    os::paths(screen).iter().find_map(|p| read(p))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_serves_images() {
        assert_eq!(kind(b"\xFF\xD8\xFF\xE0"), Some("image/jpeg"));
        assert_eq!(kind(b"\0\0\0\x18ftypheic"), Some("image/heic"));
        assert_eq!(kind(b"#!/bin/sh"), None);
        assert_eq!(kind(b""), None);
        assert!(read(Path::new("/no/such/file")).is_none());
    }
}
