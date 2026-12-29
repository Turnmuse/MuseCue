import 'dart:io';

import 'package:flutter/foundation.dart';

/// Single source of truth for cross-platform capability gating.
/// Keeps mobile (Android/iOS) and desktop (macOS/Windows/Linux) cleanly
/// separated without scattering raw `Platform.is*` checks across UI code.
class PlatformCapabilities {
  const PlatformCapabilities._();

  static bool get isWeb => kIsWeb;

  static bool get isMacOS => !kIsWeb && Platform.isMacOS;
  static bool get isWindows => !kIsWeb && Platform.isWindows;
  static bool get isLinux => !kIsWeb && Platform.isLinux;
  static bool get isAndroid => !kIsWeb && Platform.isAndroid;
  static bool get isIOS => !kIsWeb && Platform.isIOS;

  static bool get isMobile => isAndroid || isIOS;
  static bool get isDesktop => isMacOS || isWindows || isLinux;

  static bool get supportsDesktopWindowControls => isMacOS || isWindows;
  static bool get supportsNotchDocking => isMacOS;
  static bool get supportsCaptureExclusion => isMacOS || isWindows;
  static bool get supportsClickThrough => isMacOS || isWindows;
  static bool get supportsGlobalHotkeys => isMacOS || isWindows;
  static bool get supportsMcpServer => isDesktop;
  static bool get supportsDirectorWebRemote => !kIsWeb;
}
