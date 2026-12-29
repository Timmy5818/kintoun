//! Windows：用「分層視窗」顯示，每個像素各有透明度；座標單位是實際像素。
//!
//! 注意：不要呼叫 winit 會改視窗樣式的函式（set_window_level、set_cursor_hittest…），
//! winit 會整組重寫樣式，把我們加的 WS_EX_LAYERED 弄掉，畫面就消失了。

use crate::{
    config::Level,
    layout::{Rect, Screen},
};
use std::{cell::Cell, ptr};
use tray_icon::menu::{ContextMenu, Menu};
use windows_sys::Win32::{
    Foundation::{HWND, LPARAM, POINT, RECT, SIZE},
    Graphics::Gdi::*,
    UI::{
        HiDpi::{GetDpiForMonitor, MDT_EFFECTIVE_DPI},
        WindowsAndMessaging::*,
    },
};
use winit::{
    event_loop::EventLoop,
    platform::windows::{EventLoopBuilderExtWindows, WindowAttributesExtWindows},
    raw_window_handle::{HasWindowHandle, RawWindowHandle},
    window::{Window, WindowAttributes},
};

pub fn event_loop<T: 'static>() -> EventLoop<T> {
    // winit 會把程式設成「每個螢幕各自縮放」，文字與人物才不會被系統放大變糊
    EventLoop::with_user_event()
        .with_dpi_aware(true)
        .build()
        .expect("無法啟動事件迴圈")
}

pub fn window_attributes(a: WindowAttributes) -> WindowAttributes {
    a.with_skip_taskbar(true).with_undecorated_shadow(false)
}

/// 畫面緩衝區（DIB），大小改變才重建
struct Dib {
    dc: HDC,
    bmp: HBITMAP,
    old: HGDIOBJ,
    bits: *mut u8,
    w: usize,
    h: usize,
}

impl Dib {
    fn new(w: usize, h: usize) -> Option<Dib> {
        // SAFETY: 標準 GDI 建立流程，每個控制代碼都檢查過
        unsafe {
            let dc = CreateCompatibleDC(ptr::null_mut());
            if dc.is_null() {
                return None;
            }
            let mut bi: BITMAPINFO = std::mem::zeroed();
            bi.bmiHeader = BITMAPINFOHEADER {
                biSize: size_of::<BITMAPINFOHEADER>() as u32,
                biWidth: w as i32,
                biHeight: -(h as i32), // 負的＝由上往下
                biPlanes: 1,
                biBitCount: 32,
                biCompression: BI_RGB,
                ..bi.bmiHeader
            };
            let mut bits = ptr::null_mut();
            let bmp = CreateDIBSection(dc, &bi, DIB_RGB_COLORS, &mut bits, ptr::null_mut(), 0);
            if bmp.is_null() || bits.is_null() {
                DeleteDC(dc);
                return None;
            }
            let old = SelectObject(dc, bmp);
            Some(Dib {
                dc,
                bmp,
                old,
                bits: bits.cast(),
                w,
                h,
            })
        }
    }
}

impl Drop for Dib {
    fn drop(&mut self) {
        // SAFETY: 都是自己建立、只釋放一次
        unsafe {
            SelectObject(self.dc, self.old);
            DeleteObject(self.bmp);
            DeleteDC(self.dc);
        }
    }
}

pub struct Surface {
    hwnd: HWND,
    dib: Cell<Option<Dib>>,
    through: bool,
}

unsafe extern "system" fn add_monitor(m: HMONITOR, _: HDC, _: *mut RECT, out: LPARAM) -> i32 {
    // SAFETY: out 是 screens() 裡的 Vec，列舉期間一直有效
    let list = unsafe { &mut *(out as *mut Vec<Screen>) };
    let mut mi = MONITORINFO {
        cbSize: size_of::<MONITORINFO>() as u32,
        ..Default::default()
    };
    let (mut dx, mut dy) = (96u32, 96u32);
    // SAFETY: 指標都指向本地變數
    unsafe {
        if GetMonitorInfoW(m, &mut mi) == 0 {
            return 1;
        }
        GetDpiForMonitor(m, MDT_EFFECTIVE_DPI, &mut dx, &mut dy);
    }
    let r = mi.rcWork;
    let s = Screen {
        work: Rect {
            x: r.left as f64,
            y: r.top as f64,
            w: (r.right - r.left) as f64,
            h: (r.bottom - r.top) as f64,
        },
        ui: dx as f64 / 96.0,
        px: 1.0,
    };
    // 主螢幕放第一個
    if mi.dwFlags & 1 != 0 {
        list.insert(0, s)
    } else {
        list.push(s)
    }
    1
}

impl Surface {
    pub fn new(w: &Window) -> Self {
        let RawWindowHandle::Win32(h) = w.window_handle().expect("拿不到視窗").as_raw() else {
            unreachable!("Windows 一定是 Win32")
        };
        let hwnd = h.hwnd.get() as HWND;
        // SAFETY: hwnd 是剛建立好的視窗
        unsafe {
            let ex = GetWindowLongPtrW(hwnd, GWL_EXSTYLE) as u32;
            let ex = (ex | WS_EX_LAYERED | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE) & !WS_EX_APPWINDOW;
            SetWindowLongPtrW(hwnd, GWL_EXSTYLE, ex as isize);
        }
        Surface {
            hwnd,
            dib: Cell::new(None),
            through: false,
        }
    }

    pub fn screens(&self) -> Vec<Screen> {
        let mut v: Vec<Screen> = Vec::new();
        // SAFETY: 回呼只在這個呼叫期間使用 v
        unsafe {
            EnumDisplayMonitors(
                ptr::null_mut(),
                ptr::null(),
                Some(add_monitor),
                &raw mut v as LPARAM,
            );
        }
        v
    }

    pub fn cursor(&self) -> (f64, f64) {
        let mut p = POINT {
            x: i32::MIN,
            y: i32::MIN,
        };
        // SAFETY: 指向本地變數；失敗（例如鎖定畫面）時維持在螢幕外
        unsafe { GetCursorPos(&mut p) };
        (p.x as f64, p.y as f64)
    }

    pub fn set_level(&self, l: Level) {
        let order = |after| {
            // SAFETY: 只改上下順序，不動位置與大小
            unsafe {
                SetWindowPos(
                    self.hwnd,
                    after,
                    0,
                    0,
                    0,
                    0,
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE,
                )
            };
        };
        match l {
            Level::Top => order(HWND_TOPMOST),
            Level::Normal => {
                order(HWND_NOTOPMOST);
                order(HWND_TOP);
            }
            Level::Bottom => {
                order(HWND_NOTOPMOST);
                order(HWND_BOTTOM);
            }
        }
    }

    /// true = 滑鼠穿過去，點到後面的視窗
    pub fn set_click_through(&mut self, on: bool) {
        if self.through == on {
            return;
        }
        self.through = on;
        // SAFETY: hwnd 有效
        unsafe {
            let ex = GetWindowLongPtrW(self.hwnd, GWL_EXSTYLE);
            let bit = WS_EX_TRANSPARENT as isize;
            SetWindowLongPtrW(
                self.hwnd,
                GWL_EXSTYLE,
                if on { ex | bit } else { ex & !bit },
            );
        }
    }

    pub fn visible(&self) -> bool {
        true
    }

    /// 移動視窗並換上新畫面（BGRA、已乘透明度）
    pub fn present(&self, r: Rect, px: &[u8], w: usize, h: usize) {
        let dib = self
            .dib
            .take()
            .filter(|d| (d.w, d.h) == (w, h))
            .or_else(|| Dib::new(w, h));
        let Some(dib) = dib else { return };
        assert_eq!(px.len(), w * h * 4);
        let at = POINT {
            x: r.x as i32,
            y: r.y as i32,
        };
        let size = SIZE {
            cx: w as i32,
            cy: h as i32,
        };
        let blend = BLENDFUNCTION {
            BlendOp: AC_SRC_OVER as u8,
            BlendFlags: 0,
            SourceConstantAlpha: 255,
            AlphaFormat: AC_SRC_ALPHA as u8,
        };
        // SAFETY: bits 剛好有 w*h*4 位元組；其餘指標都指向本地變數
        unsafe {
            GdiFlush();
            ptr::copy_nonoverlapping(px.as_ptr(), dib.bits, px.len());
            UpdateLayeredWindow(
                self.hwnd,
                ptr::null_mut(),
                &at,
                &size,
                dib.dc,
                &POINT { x: 0, y: 0 },
                0,
                &blend,
                ULW_ALPHA,
            );
        }
        self.dib.set(Some(dib));
    }

    pub fn popup(&self, menu: &Menu) {
        // SAFETY: hwnd 有效
        unsafe { menu.show_context_menu_for_hwnd(self.hwnd as isize, None) };
    }
}

/// 視窗屬於哪個執行檔（小寫檔名）
fn exe_of(hwnd: HWND) -> Option<(String, String)> {
    use windows_sys::Win32::{
        Foundation::CloseHandle,
        System::Threading::{
            OpenProcess, PROCESS_QUERY_LIMITED_INFORMATION, QueryFullProcessImageNameW,
        },
    };
    let (mut pid, mut buf, mut n) = (0u32, [0u16; 1024], 1024u32);
    // SAFETY: 緩衝區長度一致；控制代碼用完就關
    let ok = unsafe {
        GetWindowThreadProcessId(hwnd, &mut pid);
        let p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, 0, pid);
        if p.is_null() {
            return None;
        }
        let ok = QueryFullProcessImageNameW(p, 0, buf.as_mut_ptr(), &mut n);
        CloseHandle(p);
        ok
    };
    let path = String::from_utf16_lossy(&buf[..n as usize]);
    let stem = std::path::Path::new(&path)
        .file_stem()?
        .to_string_lossy()
        .into_owned();
    (ok != 0).then(|| (stem.to_lowercase(), stem))
}

unsafe extern "system" fn add_app(h: HWND, out: LPARAM) -> i32 {
    // SAFETY: out 是 running_apps() 裡的 Vec，列舉期間一直有效
    unsafe {
        let list = &mut *(out as *mut Vec<(String, String)>);
        let tool = GetWindowLongPtrW(h, GWL_EXSTYLE) as u32 & WS_EX_TOOLWINDOW != 0;
        if IsWindowVisible(h) != 0 && !tool && GetWindowTextLengthW(h) > 0 {
            list.extend(exe_of(h));
        }
    }
    1
}

/// 這個行程還在不在
pub fn alive(pid: u32) -> bool {
    use windows_sys::Win32::{
        Foundation::{CloseHandle, WAIT_TIMEOUT},
        System::Threading::{OpenProcess, PROCESS_SYNCHRONIZE, WaitForSingleObject},
    };
    // SAFETY: 控制代碼用完就關
    unsafe {
        let p = OpenProcess(PROCESS_SYNCHRONIZE, 0, pid);
        if p.is_null() {
            return false;
        }
        let on = WaitForSingleObject(p, 0) == WAIT_TIMEOUT; // 還沒結束才會等到逾時
        CloseHandle(p);
        on
    }
}

/// 正在執行、有視窗的程式：（id, 名稱）
pub fn running_apps() -> Vec<(String, String)> {
    let mut v: Vec<(String, String)> = Vec::new();
    // SAFETY: 回呼只在這個呼叫期間使用 v
    unsafe { EnumWindows(Some(add_app), &raw mut v as LPARAM) };
    // 系統自己的視窗，選了也沒意義
    const SYSTEM: [&str; 6] = [
        "applicationframehost",
        "textinputhost",
        "systemsettings",
        "shellexperiencehost",
        "kumohane",
        "kintoun",
    ];
    v.retain(|a| !SYSTEM.contains(&a.0.as_str()));
    v.sort();
    v.dedup_by(|a, b| a.0 == b.0);
    v
}

pub fn front_app() -> Option<String> {
    // SAFETY: 沒有參數
    let h = unsafe { GetForegroundWindow() };
    (!h.is_null()).then(|| exe_of(h)).flatten().map(|a| a.0)
}

/// 多久沒動滑鼠和鍵盤
pub fn input_idle() -> std::time::Duration {
    use windows_sys::Win32::{
        System::SystemInformation::GetTickCount,
        UI::Input::KeyboardAndMouse::{GetLastInputInfo, LASTINPUTINFO},
    };
    let mut i = LASTINPUTINFO {
        cbSize: size_of::<LASTINPUTINFO>() as u32,
        dwTime: 0,
    };
    // SAFETY: 指向本地變數；計時器每 49 天會歸零，用 wrapping_sub 處理
    let ms = unsafe {
        if GetLastInputInfo(&mut i) == 0 {
            return std::time::Duration::ZERO;
        }
        GetTickCount().wrapping_sub(i.dwTime)
    };
    std::time::Duration::from_millis(ms as u64)
}

/// 介面語言（zh-TW、ja-JP…）
pub fn languages() -> Vec<String> {
    use windows_sys::Win32::Globalization::GetUserDefaultLocaleName;
    let mut b = [0u16; 85];
    // SAFETY: 長度與緩衝區一致
    let n = unsafe { GetUserDefaultLocaleName(b.as_mut_ptr(), b.len() as i32) };
    vec![String::from_utf16_lossy(&b[..(n.max(1) - 1) as usize])]
}

/// 工作列是不是淺色（「設定 → 個人化 → 色彩 → 選擇您的模式」的 Windows 部分）。
/// 讀不到（Windows 10 早期版本）就當深色，Windows 預設是深色工作列
pub fn taskbar_is_light() -> bool {
    use windows_sys::Win32::System::Registry::{HKEY_CURRENT_USER, RRF_RT_REG_DWORD, RegGetValueW};
    let key: Vec<u16> = "Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize\0".encode_utf16().collect();
    let name: Vec<u16> = "SystemUsesLightTheme\0".encode_utf16().collect();
    let mut v: u32 = 0;
    let mut n = std::mem::size_of::<u32>() as u32;
    // SAFETY: 字串以 0 結尾，v 和 n 在呼叫期間有效
    let r = unsafe {
        RegGetValueW(HKEY_CURRENT_USER, key.as_ptr(), name.as_ptr(), RRF_RT_REG_DWORD, std::ptr::null_mut(), (&raw mut v).cast(), &raw mut n)
    };
    r == 0 && v == 1
}
