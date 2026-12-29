//! macOS：用一個 CALayer 顯示畫面；座標單位是「點」，左上角為原點。

use crate::{
    config::Level,
    layout::{Rect, Screen},
};
use objc2::{MainThreadMarker, rc::Retained};
use objc2_app_kit::{
    NSEvent, NSScreen, NSView, NSWindow, NSWindowCollectionBehavior, NSWindowOcclusionState,
};
use objc2_core_foundation::{CFData, CFRetained, CGPoint, CGRect, CGSize};
use objc2_core_graphics::{
    CGBitmapInfo, CGColorRenderingIntent, CGColorSpace, CGDataProvider, CGImage, CGImageAlphaInfo,
    CGImageByteOrderInfo, CGWindowLevelForKey, CGWindowLevelKey, kCGColorSpaceSRGB,
};
use objc2_quartz_core::{CALayer, CATransaction};
use tray_icon::menu::{ContextMenu, Menu};
use winit::{
    event_loop::EventLoop,
    platform::macos::{ActivationPolicy, EventLoopBuilderExtMacOS, WindowAttributesExtMacOS},
    raw_window_handle::{HasWindowHandle, RawWindowHandle},
    window::{Window, WindowAttributes},
};

pub fn event_loop<T: 'static>() -> EventLoop<T> {
    EventLoop::with_user_event()
        .with_activation_policy(ActivationPolicy::Accessory) // 不出現在 Dock
        .with_default_menu(false)
        .build()
        .expect("無法啟動事件迴圈")
}

pub fn window_attributes(a: WindowAttributes) -> WindowAttributes {
    a.with_accepts_first_mouse(true).with_has_shadow(false)
}

/// 主螢幕高度，用來把 macOS 的「往上為正」換成「往下為正」
fn flip_height(mtm: MainThreadMarker) -> f64 {
    NSScreen::screens(mtm)
        .firstObject()
        .map_or(0.0, |s| s.frame().size.height)
}

pub struct Surface {
    view: Retained<NSView>,
    window: Retained<NSWindow>,
    layer: Retained<CALayer>,
    space: CFRetained<CGColorSpace>,
    mtm: MainThreadMarker,
    through: bool,
}

impl Surface {
    pub fn new(w: &Window) -> Self {
        let mtm = MainThreadMarker::new().expect("視窗要在主執行緒建立");
        let RawWindowHandle::AppKit(h) = w.window_handle().expect("拿不到視窗").as_raw()
        else {
            unreachable!("macOS 一定是 AppKit")
        };
        // SAFETY: winit 保證視窗存在期間這個 NSView 指標有效；retain 後由我們共同持有
        let view =
            unsafe { Retained::retain(h.ns_view.as_ptr().cast::<NSView>()) }.expect("NSView");
        let window = view.window().expect("NSWindow");
        window.setCollectionBehavior(
            NSWindowCollectionBehavior::CanJoinAllSpaces
                | NSWindowCollectionBehavior::Stationary
                | NSWindowCollectionBehavior::FullScreenAuxiliary
                | NSWindowCollectionBehavior::IgnoresCycle,
        );
        view.setWantsLayer(true);
        let layer = CALayer::new();
        view.layer().expect("已要求圖層").addSublayer(&layer);
        let space = CGColorSpace::with_name(Some(unsafe { kCGColorSpaceSRGB })).expect("sRGB");
        Surface {
            view,
            window,
            layer,
            space,
            mtm,
            through: false,
        }
    }

    pub fn screens(&self) -> Vec<Screen> {
        let top = flip_height(self.mtm);
        NSScreen::screens(self.mtm)
            .iter()
            .map(|s| {
                let v = s.visibleFrame();
                Screen {
                    work: Rect {
                        x: v.origin.x,
                        y: top - v.origin.y - v.size.height,
                        w: v.size.width,
                        h: v.size.height,
                    },
                    ui: 1.0,
                    px: s.backingScaleFactor(),
                }
            })
            .collect()
    }

    pub fn cursor(&self) -> (f64, f64) {
        let p = NSEvent::mouseLocation();
        (p.x, flip_height(self.mtm) - p.y)
    }

    pub fn set_level(&self, l: Level) {
        self.window.setLevel(match l {
            Level::Top => 3,    // NSFloatingWindowLevel
            Level::Normal => 0, // NSNormalWindowLevel
            Level::Bottom => {
                CGWindowLevelForKey(CGWindowLevelKey::DesktopIconWindowLevelKey) as isize + 1
            }
        });
        if l == Level::Bottom {
            self.window.orderBack(None);
        } else {
            self.window.orderFrontRegardless();
        }
    }

    /// true = 滑鼠穿過去，點到後面的視窗
    pub fn set_click_through(&mut self, on: bool) {
        if self.through != on {
            self.through = on;
            self.window.setIgnoresMouseEvents(on);
        }
    }

    /// 完全被蓋住時不必畫
    pub fn visible(&self) -> bool {
        self.window
            .occlusionState()
            .contains(NSWindowOcclusionState::Visible)
    }

    /// 移動視窗並換上新畫面（BGRA、已乘透明度）
    pub fn present(&self, r: Rect, px: &[u8], w: usize, h: usize) {
        let frame = CGRect {
            origin: CGPoint {
                x: r.x,
                y: flip_height(self.mtm) - r.y - r.h,
            },
            size: CGSize {
                width: r.w,
                height: r.h,
            },
        };
        let provider = CGDataProvider::with_cf_data(Some(&CFData::from_bytes(px)));
        let info = CGBitmapInfo(
            CGImageAlphaInfo::PremultipliedFirst.0 | CGImageByteOrderInfo::Order32Little.0,
        );
        // SAFETY: 寬高與每列長度跟 px 的大小一致；decode 可以是空指標
        let image = unsafe {
            CGImage::new(
                w,
                h,
                8,
                32,
                w * 4,
                Some(&self.space),
                info,
                provider.as_deref(),
                std::ptr::null(),
                false,
                CGColorRenderingIntent::RenderingIntentDefault,
            )
        };
        CATransaction::begin();
        CATransaction::setDisableActions(true); // 不要淡入淡出
        if self.window.frame() != frame {
            self.window.setFrame_display(frame, false);
        }
        self.layer.setFrame(CGRect {
            origin: CGPoint { x: 0.0, y: 0.0 },
            size: frame.size,
        });
        self.layer.setContentsScale(h as f64 / r.h);
        // SAFETY: CGImage 是 CALayer.contents 接受的型別
        unsafe { self.layer.setContents(image.as_deref().map(|i| i.as_ref())) };
        CATransaction::commit();
    }

    pub fn popup(&self, menu: &Menu) {
        // SAFETY: view 在 self 存在期間有效
        unsafe { menu.show_context_menu_for_nsview(Retained::as_ptr(&self.view).cast(), None) };
    }
}

/// 正在執行、有視窗的程式：（id, 名稱）
pub fn running_apps() -> Vec<(String, String)> {
    use objc2_app_kit::{NSApplicationActivationPolicy, NSWorkspace};
    let mut v: Vec<_> = NSWorkspace::sharedWorkspace()
        .runningApplications()
        .iter()
        .filter(|a| a.activationPolicy() == NSApplicationActivationPolicy::Regular)
        .filter_map(|a| {
            Some((
                a.bundleIdentifier()?.to_string(),
                a.localizedName()?.to_string(),
            ))
        })
        .collect();
    v.sort_by(|a, b| a.1.cmp(&b.1));
    v.dedup_by(|a, b| a.0 == b.0);
    v
}

pub fn front_app() -> Option<String> {
    use objc2_app_kit::NSWorkspace;
    let a = NSWorkspace::sharedWorkspace().frontmostApplication()?;
    Some(a.bundleIdentifier()?.to_string())
}

/// 多久沒動滑鼠和鍵盤
pub fn input_idle() -> std::time::Duration {
    use objc2_core_graphics::{CGEventSource, CGEventSourceStateID, CGEventType};
    let any = CGEventType(u32::MAX); // kCGAnyInputEventType
    let s = CGEventSource::seconds_since_last_event_type(
        CGEventSourceStateID::CombinedSessionState,
        any,
    );
    std::time::Duration::from_secs_f64(s.clamp(0.0, 1e9))
}

/// 介面語言（zh-Hant-TW、ja-JP…）
pub fn languages() -> Vec<String> {
    objc2_foundation::NSLocale::preferredLanguages()
        .iter()
        .map(|s| s.to_string())
        .collect()
}

/// 這個行程還在不在
pub fn alive(pid: u32) -> bool {
    unsafe extern "C" {
        fn kill(pid: i32, sig: i32) -> i32;
    }
    // SAFETY: 訊號 0 只檢查，不會真的送出；0 和負數是「一整群」，擋掉
    i32::try_from(pid).is_ok_and(|p| p > 0 && unsafe { kill(p, 0) } == 0)
}

/// Windows 才有工作列深淺之分；macOS 的選單列圖示是範本圖，系統自己變色
pub fn taskbar_is_light() -> bool {
    true
}
