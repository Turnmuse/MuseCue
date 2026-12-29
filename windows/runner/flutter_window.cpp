#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

#ifndef WDA_EXCLUDEFROMCAPTURE
#define WDA_EXCLUDEFROMCAPTURE 0x00000011
#endif

namespace {

constexpr int kHotkeyTogglePlayPause = 1;
constexpr int kHotkeyToggleClickThrough = 2;
constexpr int kHotkeyToggleVisibility = 3;
constexpr int kHotkeyCycleWindowMode = 4;

struct MonitorEntry {
  std::string id;
  bool is_primary;
  RECT full;
  RECT work;
};

BOOL CALLBACK EnumMonitorsProc(HMONITOR monitor,
                               HDC /*hdc*/,
                               LPRECT /*rect*/,
                               LPARAM data) {
  auto* entries = reinterpret_cast<std::vector<MonitorEntry>*>(data);
  MONITORINFOEXA info = {};
  info.cbSize = sizeof(MONITORINFOEXA);
  if (GetMonitorInfoA(monitor, &info)) {
    const bool is_primary = (info.dwFlags & MONITORINFOF_PRIMARY) != 0;
    entries->push_back(MonitorEntry{
        is_primary ? "primary" : std::string(info.szDevice),
        is_primary,
        info.rcMonitor,
        info.rcWork,
    });
  }
  return TRUE;
}

double GetDoubleArg(const flutter::EncodableMap& args,
                    const std::string& key,
                    double fallback) {
  auto it = args.find(flutter::EncodableValue(key));
  if (it == args.end()) return fallback;
  if (std::holds_alternative<double>(it->second)) {
    return std::get<double>(it->second);
  }
  if (std::holds_alternative<int32_t>(it->second)) {
    return static_cast<double>(std::get<int32_t>(it->second));
  }
  if (std::holds_alternative<int64_t>(it->second)) {
    return static_cast<double>(std::get<int64_t>(it->second));
  }
  return fallback;
}

bool GetBoolArg(const flutter::EncodableMap& args,
                const std::string& key,
                bool fallback) {
  auto it = args.find(flutter::EncodableValue(key));
  if (it == args.end()) return fallback;
  if (std::holds_alternative<bool>(it->second)) {
    return std::get<bool>(it->second);
  }
  return fallback;
}

std::string GetStringArg(const flutter::EncodableMap& args,
                         const std::string& key,
                         const std::string& fallback) {
  auto it = args.find(flutter::EncodableValue(key));
  if (it == args.end()) return fallback;
  if (std::holds_alternative<std::string>(it->second)) {
    return std::get<std::string>(it->second);
  }
  return fallback;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  // Enable dark immersive native titlebar on Windows 10/11.
  BOOL use_dark_mode = TRUE;
  if (FAILED(DwmSetWindowAttribute(GetHandle(), 20, &use_dark_mode,
                                   sizeof(use_dark_mode)))) {
    DwmSetWindowAttribute(GetHandle(), 19, &use_dark_mode,
                          sizeof(use_dark_mode));
  }
  SetupDesktopWindowChannel();

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });
  flutter_controller_->ForceRedraw();
  return true;
}

void FlutterWindow::OnDestroy() {
  UnregisterDefaultHotkeys(GetHandle());
  desktop_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }
  Win32Window::OnDestroy();
}

void FlutterWindow::SetupDesktopWindowChannel() {
  desktop_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.turnmuse.musecue/desktop_window",
          &flutter::StandardMethodCodec::GetInstance());

  desktop_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        HWND hwnd = GetHandle();
        flutter::EncodableMap args;
        if (call.arguments() &&
            std::holds_alternative<flutter::EncodableMap>(*call.arguments())) {
          args = std::get<flutter::EncodableMap>(*call.arguments());
        }

        const auto& method = call.method_name();
        if (method == "setTransparentBackground") {
          const bool enabled = GetBoolArg(args, "enabled", false);
          MARGINS margins = enabled ? MARGINS{-1, -1, -1, -1}
                                    : MARGINS{0, 0, 0, 0};
          DwmExtendFrameIntoClientArea(hwnd, &margins);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setAlwaysOnTop") {
          const bool enabled = GetBoolArg(args, "enabled", false);
          SetWindowPos(hwnd, enabled ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0,
                       0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setExcludeFromCapture") {
          const bool enabled = GetBoolArg(args, "enabled", false);
          SetWindowDisplayAffinity(hwnd, enabled ? WDA_EXCLUDEFROMCAPTURE
                                                 : WDA_NONE);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setClickThrough") {
          const bool enabled = GetBoolArg(args, "enabled", false);
          LONG_PTR ex_style = GetWindowLongPtr(hwnd, GWL_EXSTYLE);
          if (enabled) {
            ex_style |= (WS_EX_LAYERED | WS_EX_TRANSPARENT);
            SetWindowLongPtr(hwnd, GWL_EXSTYLE, ex_style);
            SetLayeredWindowAttributes(hwnd, 0, 255, LWA_ALPHA);
          } else {
            ex_style &= ~(WS_EX_TRANSPARENT | WS_EX_LAYERED);
            SetWindowLongPtr(hwnd, GWL_EXSTYLE, ex_style);
          }
          SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
                       SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER |
                           SWP_FRAMECHANGED);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setWindowStyle") {
          const std::string mode = GetStringArg(args, "mode", "normal");
          LONG_PTR style = GetWindowLongPtr(hwnd, GWL_STYLE);
          if (mode == "normal") {
            style |= (WS_OVERLAPPEDWINDOW);
            style &= ~WS_POPUP;
          } else {
            style &= ~(WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX | WS_MAXIMIZEBOX);
            style |= (WS_POPUP | WS_THICKFRAME);
          }
          suppress_bounds_events_ = true;
          SetWindowLongPtr(hwnd, GWL_STYLE, style);
          SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
                       SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER |
                           SWP_FRAMECHANGED);
          suppress_bounds_events_ = false;
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setWindowBounds") {
          RECT cur = {};
          GetWindowRect(hwnd, &cur);
          const int x = static_cast<int>(GetDoubleArg(args, "x", cur.left));
          const int y = static_cast<int>(GetDoubleArg(args, "y", cur.top));
          const int w = std::max(
              320,
              static_cast<int>(GetDoubleArg(args, "width", cur.right - cur.left)));
          const int h = std::max(
              110,
              static_cast<int>(GetDoubleArg(args, "height", cur.bottom - cur.top)));
          suppress_bounds_events_ = true;
          SetWindowPos(hwnd, nullptr, x, y, w, h, SWP_NOZORDER | SWP_NOACTIVATE);
          suppress_bounds_events_ = false;
          result->Success(flutter::EncodableValue(CurrentBoundsMap(hwnd)));
        } else if (method == "getWindowBounds") {
          result->Success(flutter::EncodableValue(CurrentBoundsMap(hwnd)));
        } else if (method == "getDisplaysInfo") {
          result->Success(flutter::EncodableValue(GetDisplaysInfo()));
        } else if (method == "dockToTop") {
          const std::string display_id =
              GetStringArg(args, "displayId", "primary");
          const double w = GetDoubleArg(args, "width", 680.0);
          const double h = GetDoubleArg(args, "height", 210.0);
          const double offset = GetDoubleArg(args, "horizontalOffset", 0.0);
          result->Success(flutter::EncodableValue(
              DockToTop(hwnd, display_id, w, h, offset)));
        } else if (method == "startWindowDrag") {
          ReleaseCapture();
          SendMessage(hwnd, WM_NCLBUTTONDOWN, HTCAPTION, 0);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setVisible") {
          const bool visible = GetBoolArg(args, "visible", true);
          ShowWindow(hwnd, visible ? SW_SHOW : SW_HIDE);
          result->Success(flutter::EncodableValue(visible));
        } else if (method == "toggleVisibility") {
          const bool now_visible = IsWindowVisible(hwnd) == TRUE;
          ShowWindow(hwnd, now_visible ? SW_HIDE : SW_SHOW);
          result->Success(flutter::EncodableValue(!now_visible));
        } else if (method == "registerGlobalHotkeys") {
          RegisterDefaultHotkeys(hwnd);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "unregisterGlobalHotkeys") {
          UnregisterDefaultHotkeys(hwnd);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "checkAccessibilityPermission") {
          result->Success(flutter::EncodableValue(true));
        } else {
          result->NotImplemented();
        }
      });
}

void FlutterWindow::RegisterDefaultHotkeys(HWND hwnd) {
  UnregisterDefaultHotkeys(hwnd);
  const UINT mods = MOD_CONTROL | MOD_SHIFT | MOD_NOREPEAT;
  RegisterHotKey(hwnd, kHotkeyTogglePlayPause, mods, VK_SPACE);
  RegisterHotKey(hwnd, kHotkeyToggleClickThrough, mods, 'P');
  RegisterHotKey(hwnd, kHotkeyToggleVisibility, mods, 'H');
  RegisterHotKey(hwnd, kHotkeyCycleWindowMode, mods, 'M');
  hotkeys_registered_ = true;
}

void FlutterWindow::UnregisterDefaultHotkeys(HWND hwnd) {
  if (!hotkeys_registered_) return;
  UnregisterHotKey(hwnd, kHotkeyTogglePlayPause);
  UnregisterHotKey(hwnd, kHotkeyToggleClickThrough);
  UnregisterHotKey(hwnd, kHotkeyToggleVisibility);
  UnregisterHotKey(hwnd, kHotkeyCycleWindowMode);
  hotkeys_registered_ = false;
}

flutter::EncodableMap FlutterWindow::CurrentBoundsMap(HWND hwnd) {
  RECT r = {};
  GetWindowRect(hwnd, &r);
  std::string display_id = "primary";
  HMONITOR monitor = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
  if (monitor != nullptr) {
    MONITORINFOEXA info = {};
    info.cbSize = sizeof(MONITORINFOEXA);
    if (GetMonitorInfoA(monitor, &info)) {
      const bool is_primary = (info.dwFlags & MONITORINFOF_PRIMARY) != 0;
      display_id = is_primary ? "primary" : std::string(info.szDevice);
    }
  }
  flutter::EncodableMap map;
  map[flutter::EncodableValue("x")] = static_cast<double>(r.left);
  map[flutter::EncodableValue("y")] = static_cast<double>(r.top);
  map[flutter::EncodableValue("width")] = static_cast<double>(r.right - r.left);
  map[flutter::EncodableValue("height")] = static_cast<double>(r.bottom - r.top);
  map[flutter::EncodableValue("displayId")] = display_id;
  return map;
}

flutter::EncodableList FlutterWindow::GetDisplaysInfo() {
  std::vector<MonitorEntry> entries;
  EnumDisplayMonitors(nullptr, nullptr, EnumMonitorsProc,
                      reinterpret_cast<LPARAM>(&entries));
  flutter::EncodableList list;
  for (const auto& e : entries) {
    flutter::EncodableMap m;
    m[flutter::EncodableValue("id")] = e.id;
    m[flutter::EncodableValue("isPrimary")] = e.is_primary;
    m[flutter::EncodableValue("x")] = static_cast<double>(e.full.left);
    m[flutter::EncodableValue("y")] = static_cast<double>(e.full.top);
    m[flutter::EncodableValue("width")] =
        static_cast<double>(e.full.right - e.full.left);
    m[flutter::EncodableValue("height")] =
        static_cast<double>(e.full.bottom - e.full.top);
    m[flutter::EncodableValue("visibleX")] = static_cast<double>(e.work.left);
    m[flutter::EncodableValue("visibleY")] = static_cast<double>(e.work.top);
    m[flutter::EncodableValue("visibleWidth")] =
        static_cast<double>(e.work.right - e.work.left);
    m[flutter::EncodableValue("visibleHeight")] =
        static_cast<double>(e.work.bottom - e.work.top);
    m[flutter::EncodableValue("hasNotch")] = false;
    m[flutter::EncodableValue("safeTopInset")] = 0.0;
    list.push_back(flutter::EncodableValue(m));
  }
  return list;
}

flutter::EncodableMap FlutterWindow::DockToTop(HWND hwnd,
                                               const std::string& display_id,
                                               double width,
                                               double height,
                                               double horizontal_offset) {
  std::vector<MonitorEntry> entries;
  EnumDisplayMonitors(nullptr, nullptr, EnumMonitorsProc,
                      reinterpret_cast<LPARAM>(&entries));
  if (entries.empty()) {
    return CurrentBoundsMap(hwnd);
  }
  const MonitorEntry* target = &entries.front();
  for (const auto& e : entries) {
    if (e.id == display_id) {
      target = &e;
      break;
    }
  }
  const int screen_w = target->full.right - target->full.left;
  const int work_h = target->work.bottom - target->work.top;
  const int clamped_w =
      std::clamp(static_cast<int>(width), 320, std::max(320, screen_w));
  const int clamped_h =
      std::clamp(static_cast<int>(height), 110, std::max(110, work_h));

  int x = target->full.left + (screen_w - clamped_w) / 2 +
          static_cast<int>(horizontal_offset);
  x = std::clamp(x, static_cast<int>(target->full.left),
                 static_cast<int>(target->full.right) - clamped_w);
  const int y = target->work.top;

  suppress_bounds_events_ = true;
  SetWindowPos(hwnd, nullptr, x, y, clamped_w, clamped_h,
               SWP_NOZORDER | SWP_NOACTIVATE);
  suppress_bounds_events_ = false;
  return CurrentBoundsMap(hwnd);
}

void FlutterWindow::EmitBoundsChanged(HWND hwnd) {
  if (suppress_bounds_events_ || !desktop_channel_) return;
  desktop_channel_->InvokeMethod(
      "onWindowBoundsChanged",
      std::make_unique<flutter::EncodableValue>(CurrentBoundsMap(hwnd)));
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      if (flutter_controller_) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
    case WM_EXITSIZEMOVE:
      EmitBoundsChanged(hwnd);
      break;
    case WM_HOTKEY: {
      std::string action;
      switch (static_cast<int>(wparam)) {
        case kHotkeyTogglePlayPause:
          action = "togglePlayPause";
          break;
        case kHotkeyToggleClickThrough:
          action = "toggleClickThrough";
          break;
        case kHotkeyToggleVisibility:
          action = "toggleVisibility";
          break;
        case kHotkeyCycleWindowMode:
          action = "cycleWindowMode";
          break;
      }
      if (!action.empty() && desktop_channel_) {
        flutter::EncodableMap payload;
        payload[flutter::EncodableValue("action")] = action;
        desktop_channel_->InvokeMethod(
            "onGlobalHotkey",
            std::make_unique<flutter::EncodableValue>(payload));
      }
      break;
    }
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
