#include "flutter_window.h"

#include <cstdlib>
#include <cwchar>

#include <algorithm>
#include <optional>
#include <string>

#include <dwmapi.h>
#include <windowsx.h>
#include <commctrl.h>
#include <flutter/encodable_value.h>

#pragma comment(lib, "comctl32.lib")

namespace {
// 視窗邊框的粗細（看不見的縮放邊）
int FrameX(HWND h) {
  const UINT dpi = GetDpiForWindow(h);
  return GetSystemMetricsForDpi(SM_CXFRAME, dpi) + GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
}
int FrameY(HWND h) {
  const UINT dpi = GetDpiForWindow(h);
  return GetSystemMetricsForDpi(SM_CYFRAME, dpi) + GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
}
// 右上角自己畫的最小化、最大化、關閉（3 顆 × 46 寬）：上緣也要按得到按鈕，不能變成拉大小
bool InCaption(HWND h, LONG x) {
  RECT rc;
  GetClientRect(h, &rc);
  const double k = GetDpiForWindow(h) / 96.0;
  return x >= rc.right - static_cast<LONG>(3 * 46 * k) && x < rc.right - FrameX(h);
}
// 視窗照每個像素的透明度顯示，不要系統的圓角和外框線
void Transparent(HWND hwnd) {
  // 模糊範圍給空的：不會真的模糊，只是讓透明度生效
  DWM_BLURBEHIND bb{};
  bb.dwFlags = DWM_BB_ENABLE | DWM_BB_BLURREGION;
  bb.fEnable = TRUE;
  bb.hRgnBlur = CreateRectRgn(0, 0, -1, -1);
  DwmEnableBlurBehindWindow(hwnd, &bb);
  DeleteObject(bb.hRgnBlur);
  int corner = 1;  // DWMWCP_DONOTROUND
  DwmSetWindowAttribute(hwnd, 33 /* DWMWA_WINDOW_CORNER_PREFERENCE */, &corner, sizeof(corner));
  COLORREF none = 0xFFFFFFFE;  // DWMWA_COLOR_NONE
  DwmSetWindowAttribute(hwnd, 34 /* DWMWA_BORDER_COLOR */, &none, sizeof(none));
}
// 放到最大，或用貼齊功能並排：角落要是直角
bool Square(HWND hwnd) {
  static const auto arranged = reinterpret_cast<BOOL(WINAPI*)(HWND)>(
      GetProcAddress(GetModuleHandleW(L"user32.dll"), "IsWindowArranged"));
  return IsZoomed(hwnd) || (arranged && arranged(hwnd));
}
// Flutter 畫面最上面幾個像素讓給外層視窗，才能從上緣拉動改大小
LRESULT CALLBACK TopEdge(HWND h, UINT msg, WPARAM w, LPARAM l, UINT_PTR, DWORD_PTR ref) {
  if (msg == WM_NCHITTEST) {
    HWND top = reinterpret_cast<HWND>(ref);
    POINT pt{GET_X_LPARAM(l), GET_Y_LPARAM(l)};
    ScreenToClient(top, &pt);
    if ((GetWindowLong(top, GWL_STYLE) & WS_MAXIMIZEBOX) && !IsZoomed(top) && pt.y >= 0 && pt.y < FrameY(top) && !InCaption(top, pt.x)) return HTTRANSPARENT;
  }
  return DefSubclassProc(h, msg, w, l);
}
}  // namespace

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
    {
      // 開發用：KINTOUN_TRACE=檔案 時記下收到的呼叫
      wchar_t tf[512] = {0};
      if (GetEnvironmentVariableW(L"KINTOUN_TRACE", tf, 512) > 0) {
        FILE* fp = nullptr;
        if (_wfopen_s(&fp, tf, L"a") == 0 && fp) { fprintf(fp, "native %s quick=%d\n", call.method_name().c_str(), quick_ ? 1 : 0); fclose(fp); }
      }
    }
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
      pad_ = num("pad");
      if (m == "setup") title();
      // 有回答了：搬到螢幕中間偏上（跟 Siri 一樣），之後都留在那
      if (num("screen") > 0) quick_screen_ = true;
      Fit(num("w"), num("h"), m == "setup");
      if (num("fixed") > 0) {
        // 安裝畫面：大小固定，不能拉、不能放到最大
        SetWindowLongPtr(GetHandle(), GWL_STYLE, GetWindowLongPtr(GetHandle(), GWL_STYLE) & ~WS_MAXIMIZEBOX);
      }
      if (m == "setup") {
        Show();
        Front();
      }
    } else if (m == "shape") {
      // 快速提問每塊玻璃的位置：x, y, 寬, 高, 圓角, 不透明度（邏輯像素）
      std::vector<double> g;
      if (auto l = std::get_if<flutter::EncodableList>(call.arguments()))
        for (const auto& v : *l) g.push_back(std::holds_alternative<double>(v) ? std::get<double>(v) : 0);
      if (blur_) blur_->Shape(g, GetDpiForWindow(GetHandle()) / 96.0);
    } else if (m == "title") {
      title();
    } else if (m == "focus") {
      Front();
    } else if (m == "show") {
      Show();
      Front();
    } else if (m == "drag") {
      // 按住空白處拖動視窗（快速提問沒有標題列）
      ReleaseCapture();
      SendMessage(GetHandle(), WM_NCLBUTTONDOWN, HTCAPTION, 0);
    } else if (m == "hide") {
      ShowWindow(GetHandle(), SW_HIDE);
    } else if (m == "min") {
      ShowWindow(GetHandle(), SW_MINIMIZE);
    } else if (m == "max") {
      ShowWindow(GetHandle(), IsZoomed(GetHandle()) ? SW_RESTORE : SW_MAXIMIZE);
    } else if (m == "close") {
      PostMessage(GetHandle(), WM_CLOSE, 0, 0);
    } else if (m == "isMax") {
      return result->Success(flutter::EncodableValue(IsZoomed(GetHandle()) != 0));
    } else {
      return result->NotImplemented();
    }
    result->Success();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  // 快速提問的外觀要等 goku/win 準備好之後才改（改外觀要一點時間，Dart 那邊可能已經在叫 setup 了）
  {
    wchar_t ui[16] = {0};
    GetEnvironmentVariableW(L"KINTOUN_UI", ui, 16);
    if (wcscmp(ui, L"quick") == 0) SetupQuick();
    else SetupFrame();
  }

  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  blur_ = nullptr;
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
    case WM_NCCALCSIZE:
      // 自己畫標題列：拿掉系統的標題列，左右下的縮放邊留著（看不見，但拉得動）
      if (frame_ && wparam) {
        auto* p = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
        p->rgrc[0].left += FrameX(hwnd);
        p->rgrc[0].right -= FrameX(hwnd);
        p->rgrc[0].bottom -= FrameY(hwnd);
        if (IsZoomed(hwnd)) p->rgrc[0].top += FrameY(hwnd);  // 放到最大時系統會把邊推出螢幕外
        return 0;
      }
      break;
    case WM_NCHITTEST:
      if (frame_) {
        if (!(GetWindowLong(hwnd, GWL_STYLE) & WS_MAXIMIZEBOX)) return HTCLIENT;
        const LRESULT hit = DefWindowProc(hwnd, message, wparam, lparam);
        if (hit != HTCLIENT) return hit;
        POINT pt{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
        ScreenToClient(hwnd, &pt);
        if (!IsZoomed(hwnd) && pt.y < FrameY(hwnd)) {
          RECT rc;
          GetClientRect(hwnd, &rc);
          if (pt.x < FrameX(hwnd)) return HTTOPLEFT;
          if (pt.x >= rc.right - FrameX(hwnd)) return HTTOPRIGHT;
          if (!InCaption(hwnd, pt.x)) return HTTOP;
        }
        return HTCLIENT;
      }
      break;
    case WM_WINDOWPOSCHANGED:
      if (blur_) blur_->Follow(hwnd);  // 移動、改大小、顯示、隱藏：後面的模糊跟著走
      break;
    case WM_SIZE:
      if (frame_ && channel_) {
        channel_->InvokeMethod("maxState", std::make_unique<flutter::EncodableValue>(IsZoomed(hwnd) != 0));
        channel_->InvokeMethod("square", std::make_unique<flutter::EncodableValue>(Square(hwnd)));
      }
      break;
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
    case WM_ACTIVATE:
      if (frame_ && channel_) channel_->InvokeMethod("active", std::make_unique<flutter::EncodableValue>(LOWORD(wparam) != WA_INACTIVE));
      // 快速提問：點到別的地方（視窗不再是作用中）就告訴 Dart，讓它決定要不要關
      // 自己的視窗搶走焦點（例如提示框、選檔視窗）不算點到外面
      if (quick_ && LOWORD(wparam) == WA_INACTIVE && channel_) {
        DWORD pid = 0;
        if (lparam) GetWindowThreadProcessId(reinterpret_cast<HWND>(lparam), &pid);
        if (pid != GetCurrentProcessId()) channel_->InvokeMethod("blur", nullptr);
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

// 快速提問：視窗本身完全透明，只看得到 Flutter 畫的玻璃和影子。
// 系統的壓克力會鋪滿整個長方形視窗（玻璃中間、圓角外面都看得到），所以模糊改放在後面另一個視窗，
// 只鋪在玻璃底下（GlassBlur）
void FlutterWindow::SetupQuick() {
  quick_ = true;
  HWND hwnd = GetHandle();
  SetWindowLongPtr(hwnd, GWL_STYLE, WS_POPUP | WS_CLIPCHILDREN);
  SetWindowLongPtr(hwnd, GWL_EXSTYLE, GetWindowLongPtr(hwnd, GWL_EXSTYLE) | WS_EX_TOOLWINDOW);
  Transparent(hwnd);
  blur_ = std::make_unique<GlassBlur>();
  SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_FRAMECHANGED | SWP_NOACTIVATE);
}

// 內容大小（邏輯像素）換成視窗大小；不超過螢幕的 90%×85%
void FlutterWindow::Fit(double w, double h, bool center) {
  HWND hwnd = GetHandle();
  const double k = GetDpiForWindow(hwnd) / 96.0;
  MONITORINFO mi{sizeof(mi)};
  GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTOPRIMARY), &mi);
  const RECT& work = mi.rcWork;
  if (quick_) {
    // 快速提問：第一次放在滑鼠（人物）旁邊；之後改大小時貼著人物那一邊不動
    // 位置都用玻璃本身的大小算，最後再加回四周留給影子的空間
    const LONG pad = static_cast<LONG>(pad_ * k);
    LONG ww = static_cast<LONG>((w - pad_ * 2) * k), wh = static_cast<LONG>((h - pad_ * 2) * k);
    RECT now;
    GetWindowRect(hwnd, &now);
    InflateRect(&now, -pad, -pad);
    LONG x, y;
    if (center) {
      POINT c;
      GetCursorPos(&c);
      // 人物的中線、頭頂、腳底（實際像素），或 center＝螢幕中間；沒有就看滑鼠
      wchar_t at[64] = {0};
      GetEnvironmentVariableW(L"KINTOUN_QUICK_AT", at, 64);
      double cx = 0, head = 0, feet = 0;
      const bool has_pet = swscanf_s(at, L"%lf,%lf,%lf", &cx, &head, &feet) == 3;
      quick_center_ = wcscmp(at, L"center") == 0;
      if (has_pet) c = POINT{static_cast<LONG>(cx), static_cast<LONG>((head + feet) / 2)};
      MONITORINFO cm{sizeof(cm)};
      GetMonitorInfo(MonitorFromPoint(c, MONITOR_DEFAULTTOPRIMARY), &cm);
      const RECT& wk = cm.rcWork;
      x = c.x - ww / 2;
      if (quick_center_) {
        x = (wk.left + wk.right - ww) / 2;  // 螢幕正中間（選單列圖示叫出來的、設定選「螢幕中間」）
        y = (wk.top + wk.bottom - wh) / 2;
      } else if (has_pet) {
        // 預設放在頭頂上方；上面放不下回答面板（600）才放到腳底下
        const LONG need = static_cast<LONG>(600 * k);
        quick_above_ = static_cast<LONG>(head) - need >= wk.top || static_cast<LONG>(feet) + need > wk.bottom;
        y = quick_above_ ? static_cast<LONG>(head) - static_cast<LONG>(4 * k) - wh : static_cast<LONG>(feet) + static_cast<LONG>(4 * k);
      } else {
        quick_above_ = c.y > (wk.top + wk.bottom) / 2;
        y = quick_above_ ? c.y - static_cast<LONG>(40 * k) - wh : c.y + static_cast<LONG>(40 * k);
      }
      x = std::clamp(x, wk.left + 8, std::max(wk.left + 8, wk.right - ww - 8));
      y = std::clamp(y, wk.top + 8, std::max(wk.top + 8, wk.bottom - wh - 8));
    } else if (quick_screen_) {
      x = (work.left + work.right - ww) / 2;
      y = work.top + std::max<LONG>(static_cast<LONG>(8 * k), (work.bottom - work.top) / 10);
      y = std::clamp(y, work.top + 8, std::max(work.top + 8, work.bottom - wh - 8));
    } else {
      x = now.left + ((now.right - now.left) - ww) / 2;
      y = quick_center_ ? now.top + ((now.bottom - now.top) - wh) / 2 : (quick_above_ ? now.bottom - wh : now.top);
      x = std::clamp(x, work.left + 8, std::max(work.left + 8, work.right - ww - 8));
      y = std::clamp(y, work.top + 8, std::max(work.top + 8, work.bottom - wh - 8));
    }
    SetWindowPos(hwnd, HWND_TOPMOST, x - pad, y - pad, ww + pad * 2, wh + pad * 2, SWP_NOACTIVATE);
    return;
  }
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
    // 已經有一個 Kumohane AI 視窗在同一個位置（例如「在新視窗中打開」）：往右下錯開，不然看起來像沒打開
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

// 設定、聊天視窗：像新的記事本、檔案總管一樣，標題列由 Flutter 自己畫（最小化、最大化、關閉在右上角）
void FlutterWindow::SetupFrame() {
  frame_ = true;
  HWND hwnd = GetHandle();
  MARGINS m{0, 0, 1, 0};  // 留一點點框給系統畫陰影
  DwmExtendFrameIntoClientArea(hwnd, &m);
  // 四個角由 Flutter 切成比系統更大的圓角（WinRound），圓角外面要看得到後面的視窗
  Transparent(hwnd);
  if (flutter_controller_ && flutter_controller_->view()) {
    SetWindowSubclass(flutter_controller_->view()->GetNativeWindow(), TopEdge, 1, reinterpret_cast<DWORD_PTR>(hwnd));
  }
  SetWindowPos(hwnd, nullptr, 0, 0, 0, 0, SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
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
