#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <string>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");
  // 繪圖方式：測試用 GOKU_RENDER=impeller|skia、GOKU_GPU=low|high|any 切換
  auto env = [](const wchar_t* k) {
    wchar_t v[32] = {0};
    GetEnvironmentVariableW(k, v, 32);
    return std::wstring(v);
  };
  project.set_impeller_switch(env(L"GOKU_RENDER") == L"impeller" ? flutter::ImpellerSwitch::Enabled
                              : env(L"GOKU_RENDER") == L"default" ? flutter::ImpellerSwitch::Default
                                                                   : flutter::ImpellerSwitch::Disabled);
  // 實測（三張顯示卡的電腦）：Skia＋不指定顯示卡最省，約 128 MB；Impeller 或指定內顯要多 30～90 MB
  project.set_gpu_preference(env(L"GOKU_GPU") == L"high"  ? flutter::GpuPreference::HighPerformancePreference
                             : env(L"GOKU_GPU") == L"low" ? flutter::GpuPreference::LowPowerPreference
                                                          : flutter::GpuPreference::NoPreference);

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(980, 700);
  if (!window.Create(L"Kumohane AI", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
