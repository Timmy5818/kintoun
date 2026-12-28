#ifndef RUNNER_GLASS_BLUR_H_
#define RUNNER_GLASS_BLUR_H_

#include <windows.h>

#include <memory>
#include <vector>

// 快速提問玻璃底下的模糊：放在主視窗正後面的另一個視窗，每塊玻璃各自一個圓角的模糊，其他地方全透明。
// 不能用 DWMWA_SYSTEMBACKDROP_TYPE 或 SetWindowCompositionAttribute：它們一定鋪滿整個長方形視窗，SetWindowRgn 也切不掉
class GlassBlur {
 public:
  GlassBlur();
  ~GlassBlur();
  // 每塊玻璃 6 個數字：x, y, 寬, 高, 圓角, 不透明度（邏輯像素）
  void Shape(const std::vector<double>& glass, double scale);
  // 跟著主視窗移動、顯示、隱藏
  void Follow(HWND owner);

 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;  // 系統不支援時是空的：只少了模糊，玻璃照樣看得到
};

#endif  // RUNNER_GLASS_BLUR_H_
