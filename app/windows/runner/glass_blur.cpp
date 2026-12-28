#include "glass_blur.h"

#include <DispatcherQueue.h>
#include <dwmapi.h>
#include <windows.ui.composition.interop.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.System.h>
#include <winrt/Windows.UI.Composition.Desktop.h>
#include <winrt/Windows.UI.Composition.h>

#include <algorithm>

namespace wuc = winrt::Windows::UI::Composition;

struct GlassBlur::Impl {
  HWND hwnd = nullptr;
  winrt::Windows::System::DispatcherQueueController queue{nullptr};
  wuc::Compositor comp{nullptr};
  wuc::Desktop::DesktopWindowTarget target{nullptr};
  wuc::ContainerVisual root{nullptr};
  wuc::CompositionBackdropBrush brush{nullptr};

  Impl() {
    // Compositor 需要這個執行緒有 DispatcherQueue
    DispatcherQueueOptions o{sizeof(o), DQTYPE_THREAD_CURRENT, DQTAT_COM_NONE};
    winrt::check_hresult(CreateDispatcherQueueController(
        o, reinterpret_cast<ABI::Windows::System::IDispatcherQueueController**>(winrt::put_abi(queue))));
    WNDCLASSW wc{};
    wc.lpfnWndProc = DefWindowProcW;
    wc.hInstance = GetModuleHandle(nullptr);
    wc.lpszClassName = L"KINTOUN_BLUR";
    RegisterClassW(&wc);
    hwnd = CreateWindowExW(WS_EX_NOREDIRECTIONBITMAP | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE | WS_EX_TRANSPARENT, wc.lpszClassName, L"",
                           WS_POPUP, 0, 0, 1, 1, nullptr, nullptr, wc.hInstance, nullptr);
    winrt::check_pointer(hwnd);
    BOOL on = TRUE;
    winrt::check_hresult(DwmSetWindowAttribute(hwnd, 17 /* DWMWA_USE_HOSTBACKDROPBRUSH */, &on, sizeof(on)));
    comp = wuc::Compositor();
    auto interop = comp.as<ABI::Windows::UI::Composition::Desktop::ICompositorDesktopInterop>();
    winrt::check_hresult(interop->CreateDesktopWindowTarget(
        hwnd, FALSE, reinterpret_cast<ABI::Windows::UI::Composition::Desktop::IDesktopWindowTarget**>(winrt::put_abi(target))));
    root = comp.CreateContainerVisual();
    target.Root(root);
    brush = comp.CreateHostBackdropBrush();
  }
  ~Impl() {
    if (target) target.Close();
    if (hwnd) DestroyWindow(hwnd);
  }
};

GlassBlur::GlassBlur() {
  try {
    impl_ = std::make_unique<Impl>();
  } catch (...) {  // Windows 10 沒有這個筆刷
  }
}

GlassBlur::~GlassBlur() = default;

void GlassBlur::Shape(const std::vector<double>& g, double k) {
  if (!impl_) return;
  try {
    auto kids = impl_->root.Children();
    const int n = static_cast<int>(g.size() / 6);
    while (kids.Count() > n) kids.Remove(*kids.First());
    while (kids.Count() < n) {
      auto v = impl_->comp.CreateSpriteVisual();
      v.Brush(impl_->brush);
      v.Clip(impl_->comp.CreateGeometricClip(impl_->comp.CreateRoundedRectangleGeometry()));
      kids.InsertAtTop(v);
    }
    int i = 0;
    for (const auto& v : kids) {
      const double* p = &g[static_cast<size_t>(i++) * 6];
      const float in = .5f;  // 往內縮一點，藏在玻璃的邊底下
      const float w = std::max(0.f, static_cast<float>(p[2] * k) - in * 2), h = std::max(0.f, static_cast<float>(p[3] * k) - in * 2);
      const float r = std::max(0.f, static_cast<float>(p[4] * k) - in);
      v.Offset({static_cast<float>(p[0] * k) + in, static_cast<float>(p[1] * k) + in, 0});
      v.Size({w, h});
      v.Opacity(static_cast<float>(p[5]));
      auto geo = v.Clip().as<wuc::CompositionGeometricClip>().Geometry().as<wuc::CompositionRoundedRectangleGeometry>();
      geo.Size({w, h});
      geo.CornerRadius({r, r});
    }
  } catch (...) {
  }
}

void GlassBlur::Follow(HWND owner) {
  if (!impl_) return;
  if (!IsWindowVisible(owner)) {
    ShowWindow(impl_->hwnd, SW_HIDE);
    return;
  }
  RECT r;
  GetWindowRect(owner, &r);
  SetWindowPos(impl_->hwnd, owner, r.left, r.top, r.right - r.left, r.bottom - r.top, SWP_NOACTIVATE | SWP_SHOWWINDOW);
}
