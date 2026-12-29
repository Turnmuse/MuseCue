#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>

#include "win32_window.h"

// A window that hosts a Flutter view and exposes desktop window controls
// (always-on-top, capture exclusion, click-through, top-center docking,
// transparency, and global hotkeys) over a MethodChannel.
class FlutterWindow : public Win32Window {
 public:
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void SetupDesktopWindowChannel();
  void RegisterDefaultHotkeys(HWND hwnd);
  void UnregisterDefaultHotkeys(HWND hwnd);
  void EmitBoundsChanged(HWND hwnd);
  flutter::EncodableMap CurrentBoundsMap(HWND hwnd);
  flutter::EncodableList GetDisplaysInfo();
  flutter::EncodableMap DockToTop(HWND hwnd,
                                  const std::string& display_id,
                                  double width,
                                  double height,
                                  double horizontal_offset);

  flutter::DartProject project_;
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      desktop_channel_;
  bool suppress_bounds_events_ = false;
  bool hotkeys_registered_ = false;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
