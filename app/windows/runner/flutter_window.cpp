#include "flutter_window.h"

#include <cstdlib>
#include <cwchar>

#include <algorithm>
#include <optional>
#include <string>

#include <flutter/encodable_value.h>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // 拿到資料、決定好大小才顯示（setup），避免閃一下空白
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "goku/win",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const auto* a = std::get_if<flutter::EncodableMap>(call.arguments());
    auto num = [a](const char* k) -> double {
      if (!a) return 0;
      auto it = a->find(flutter::EncodableValue(k));
      if (it == a->end()) return 0;
      if (auto d = std::get_if<double>(&it->second)) return *d;
      if (auto i = std::get_if<int32_t>(&it->second)) return *i;
      if (auto l = std::get_if<int64_t>(&it->second)) return static_cast<double>(*l);
      return 0;
    };
    auto title = [this, a]() {
      if (!a) return;
      auto it = a->find(flutter::EncodableValue("title"));
      if (it == a->end()) return;
      if (auto t = std::get_if<std::string>(&it->second)) {
        int n = MultiByteToWideChar(CP_UTF8, 0, t->c_str(), -1, nullptr, 0);
        std::wstring w(n, 0);
        MultiByteToWideChar(CP_UTF8, 0, t->c_str(), -1, w.data(), n);
        SetWindowTextW(GetHandle(), w.c_str());
      }
    };
    const auto& m = call.method_name();
    if (m == "setup" || m == "fit") {
      min_w_ = num("minW");
      min_h_ = num("minH");
      if (m == "setup") title();
      Fit(num("w"), num("h"), m == "setup");
      if (m == "setup") {
        Show();
        Front();
      }
    } else if (m == "title") {
      title();
    } else if (m == "focus") {
      Front();
    } else if (m == "drag") {
    } else {
      return result->NotImplemented();
    }
    result->Success();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_GETMINMAXINFO: {
      const double k = GetDpiForWindow(hwnd) / 96.0;
      auto* mm = reinterpret_cast<MINMAXINFO*>(lparam);
      mm->ptMinTrackSize.x = static_cast<LONG>(min_w_ * k);
      mm->ptMinTrackSize.y = static_cast<LONG>(min_h_ * k);
      return 0;
    }
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

// 內容大小（邏輯像素）換成視窗大小；不超過螢幕的 90%×85%
void FlutterWindow::Fit(double w, double h, bool center) {
  HWND hwnd = GetHandle();
  const double k = GetDpiForWindow(hwnd) / 96.0;
  MONITORINFO mi{sizeof(mi)};
  GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTOPRIMARY), &mi);
  const RECT& work = mi.rcWork;
  RECT r{0, 0, static_cast<LONG>(w * k), static_cast<LONG>(h * k)};
  AdjustWindowRectExForDpi(&r, GetWindowLong(hwnd, GWL_STYLE), FALSE,
                           GetWindowLong(hwnd, GWL_EXSTYLE), GetDpiForWindow(hwnd));
  LONG ww = r.right - r.left, wh = r.bottom - r.top;
  ww = std::min(ww, static_cast<LONG>((work.right - work.left) * 0.9));
  wh = std::min(wh, static_cast<LONG>((work.bottom - work.top) * 0.85));
  RECT now;
  GetWindowRect(hwnd, &now);
  LONG x = now.left, y = now.top;
  if (center) {
    x = work.left + ((work.right - work.left) - ww) / 2;
    y = work.top + ((work.bottom - work.top) - wh) / 2;
    // 已經有一個筋斗雲視窗在同一個位置（例如「在新視窗中打開」）：往右下錯開，不然看起來像沒打開
    struct Ctx { HWND self; LONG x, y; bool hit; } c{hwnd, x, y, false};
    for (int i = 0; i < 12; i++) {
      c.x = x; c.y = y; c.hit = false;
      EnumWindows([](HWND h, LPARAM p) -> BOOL {
        auto* c = reinterpret_cast<Ctx*>(p);
        if (h == c->self || !IsWindowVisible(h)) return TRUE;
        wchar_t cls[64];
        GetClassNameW(h, cls, 64);
        if (wcscmp(cls, L"FLUTTER_RUNNER_WIN32_WINDOW") != 0) return TRUE;
        RECT r;
        GetWindowRect(h, &r);
        if (std::abs(r.left - c->x) < 8 && std::abs(r.top - c->y) < 8) { c->hit = true; return FALSE; }
        return TRUE;
      }, reinterpret_cast<LPARAM>(&c));
      if (!c.hit) break;
      x += 32; y += 32;
    }
  }
  SetWindowPos(hwnd, nullptr, x, y, ww, wh, SWP_NOZORDER | SWP_NOACTIVATE);
}

// Windows 不讓背景程式隨便搶到最前面；借用目前最前面那個視窗的輸入佇列
void FlutterWindow::Front() {
  HWND hwnd = GetHandle();
  if (IsIconic(hwnd)) ShowWindow(hwnd, SW_RESTORE);
  HWND fg = GetForegroundWindow();
  DWORD me = GetCurrentThreadId(), them = fg ? GetWindowThreadProcessId(fg, nullptr) : 0;
  if (them && them != me) AttachThreadInput(them, me, TRUE);
  BringWindowToTop(hwnd);
  SetForegroundWindow(hwnd);
  SetFocus(hwnd);
  if (them && them != me) AttachThreadInput(them, me, FALSE);
}
