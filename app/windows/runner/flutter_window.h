#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>

#include "glass_blur.h"
#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // 設定視窗：大小、標題、叫到最前面（Dart 的 goku/win）
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  double min_w_ = 720, min_h_ = 480;
  // 快速提問（KINTOUN_UI=quick）：沒邊框的透明視窗，放在人物旁邊；模糊在後面另一個視窗（blur_）
  bool quick_ = false, quick_above_ = true, quick_center_ = false, quick_screen_ = false;
  void SetupQuick();
  std::unique_ptr<GlassBlur> blur_;
  double pad_ = 0;             // 玻璃四周留給影子的空間
  // 自己畫標題列（設定、聊天視窗）
  bool frame_ = false;
  void SetupFrame();
  void Fit(double w, double h, bool center);
  void Front();
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
