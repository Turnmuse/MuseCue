import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/core/app_diagnostics.dart';
import 'package:musecue/models/keybinding.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/commands_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kDesktopWindowPrefsKey = 'desktop_window_prefs_v1';
const _kChannelName = 'com.turnmuse.musecue/desktop_window';

class DesktopWindowState {
  final bool supported;
  final bool initialized;
  final bool visible;
  final bool isInPrompterView;
  final DesktopWindowPreferences prefs;
  final List<DesktopDisplayInfo> displays;

  const DesktopWindowState({
    required this.supported,
    this.initialized = false,
    this.visible = true,
    this.isInPrompterView = false,
    required this.prefs,
    this.displays = const [],
  });

  /// Preferred window mode used when entering the teleprompter.
  DesktopWindowMode get mode => prefs.lastMode;
  DesktopWindowProfile get activeProfile => prefs.profileFor(prefs.lastMode);

  DesktopDisplayInfo? get activeDisplay {
    if (displays.isEmpty) return null;
    return displays.firstWhere(
      (d) => d.id == activeProfile.displayId,
      orElse: () => displays.firstWhere(
        (d) => d.isPrimary,
        orElse: () => displays.first,
      ),
    );
  }

  bool get activeDisplayHasNotch => activeDisplay?.hasNotch ?? false;
  double get activeDisplaySafeTopInset => activeDisplay?.safeTopInset ?? 0.0;

  DesktopWindowState copyWith({
    bool? initialized,
    bool? visible,
    bool? isInPrompterView,
    DesktopWindowPreferences? prefs,
    List<DesktopDisplayInfo>? displays,
  }) {
    return DesktopWindowState(
      supported: supported,
      initialized: initialized ?? this.initialized,
      visible: visible ?? this.visible,
      isInPrompterView: isInPrompterView ?? this.isInPrompterView,
      prefs: prefs ?? this.prefs,
      displays: displays ?? this.displays,
    );
  }
}

class DesktopWindowNotifier extends Notifier<DesktopWindowState> {
  static const MethodChannel _channel = MethodChannel(_kChannelName);
  Timer? _saveDebounce;
  Future<void>? _initFuture;
  bool _applyingMode = false;

  @override
  DesktopWindowState build() {
    ref.onDispose(() {
      _saveDebounce?.cancel();
    });

    final initial = DesktopWindowState(
      supported: PlatformCapabilities.supportsDesktopWindowControls,
      prefs: DesktopWindowPreferences.defaults(),
    );
    if (initial.supported) {
      _channel.setMethodCallHandler(_handleNativeCallback);
      _initFuture = _bootstrap();
    }
    return initial;
  }

  Future<void> _ensureInitialized() async {
    final fut = _initFuture;
    if (fut != null) {
      await fut;
    }
  }

  Future<void> _bootstrap() async {
    final sp = await SharedPreferences.getInstance();
    final loaded = DesktopWindowPreferences.decode(
      sp.getString(_kDesktopWindowPrefsKey),
    );
    final displays = await refreshDisplays();

    state = state.copyWith(
      initialized: true,
      isInPrompterView: false,
      prefs: loaded,
      displays: displays,
    );

    // Home / Library / Settings always launch in a safe standard window so users
    // are never trapped in a borderless, transparent, or click-through window.
    await _applyNormalShell(loaded.normal);
    if (loaded.globalHotkeysEnabled) {
      await _safeInvoke('registerGlobalHotkeys');
    }
  }

  Future<List<DesktopDisplayInfo>> refreshDisplays() async {
    if (!state.supported) return const [];
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getDisplaysInfo');
      if (raw == null) return const [];
      final list = raw
          .whereType<Map<dynamic, dynamic>>()
          .map(DesktopDisplayInfo.fromMap)
          .toList();
      state = state.copyWith(displays: list);
      return list;
    } catch (_) {
      return const [];
    }
  }

  /// Called when entering the shared PrompterScreen on desktop.
  Future<void> enterPrompterView() async {
    if (!state.supported) return;
    await _ensureInitialized();
    if (state.isInPrompterView) return;

    await _saveLiveBoundsFor(DesktopWindowMode.normal);
    state = state.copyWith(isInPrompterView: true);
    AppDiagnostics.instance.recordAction(
      'window',
      'enterPrompterView',
      {'mode': state.mode.name},
    );
    await _applyModeToNative(state.mode, state.activeProfile);
  }

  /// Called when leaving the shared PrompterScreen on desktop.
  Future<void> exitPrompterView() async {
    if (!state.supported) return;
    await _ensureInitialized();
    if (!state.isInPrompterView) return;

    await _saveLiveBoundsFor(state.mode);
    state = state.copyWith(isInPrompterView: false);
    AppDiagnostics.instance.recordAction('window', 'exitPrompterView');
    await _applyNormalShell(state.prefs.normal);
  }

  Future<void> setMode(DesktopWindowMode nextMode) async {
    if (!state.supported) return;
    await _ensureInitialized();
    if (nextMode == state.mode) return;

    AppDiagnostics.instance.recordAction(
      'window',
      'setMode',
      {'from': state.mode.name, 'to': nextMode.name, 'inPrompter': state.isInPrompterView},
    );

    // Persist the current native bounds to whichever mode is actually on screen.
    final activeNativeMode =
        state.isInPrompterView ? state.mode : DesktopWindowMode.normal;
    await _saveLiveBoundsFor(activeNativeMode);

    final updatedPrefs = state.prefs.copyWith(lastMode: nextMode);
    state = state.copyWith(prefs: updatedPrefs);
    await _persist(updatedPrefs);

    if (state.isInPrompterView) {
      await _applyModeToNative(nextMode, updatedPrefs.profileFor(nextMode));
    }
  }

  Future<void> cycleMode() async {
    final next = switch (state.mode) {
      DesktopWindowMode.normal => DesktopWindowMode.floating,
      DesktopWindowMode.floating => DesktopWindowMode.topDocked,
      DesktopWindowMode.topDocked => DesktopWindowMode.normal,
    };
    await setMode(next);
  }

  Future<void> updateActiveProfile(
    DesktopWindowProfile Function(DesktopWindowProfile current) updater,
  ) =>
      updateProfileForMode(state.mode, updater);

  Future<void> updateProfileForMode(
    DesktopWindowMode targetMode,
    DesktopWindowProfile Function(DesktopWindowProfile current) updater,
  ) async {
    if (!state.supported) return;
    await _ensureInitialized();
    final prev = state.prefs.profileFor(targetMode);
    final next = updater(prev);
    final updatedPrefs = state.prefs.copyWithModeProfile(targetMode, next);
    state = state.copyWith(prefs: updatedPrefs);
    _schedulePersist(updatedPrefs);

    // Only mutate native window flags immediately when editing the live mode
    // currently displayed in the teleprompter.
    if (!state.isInPrompterView || targetMode != state.mode) return;

    if (prev.alwaysOnTop != next.alwaysOnTop) {
      await _safeInvoke('setAlwaysOnTop', {'enabled': next.alwaysOnTop});
    }
    if (prev.excludeFromCapture != next.excludeFromCapture) {
      await _safeInvoke('setExcludeFromCapture', {
        'enabled': next.excludeFromCapture,
      });
    }
    if (prev.clickThrough != next.clickThrough) {
      await _safeInvoke('setClickThrough', {'enabled': next.clickThrough});
    }
    if (targetMode == DesktopWindowMode.topDocked &&
        (prev.notchAlignment != next.notchAlignment ||
            prev.horizontalOffset != next.horizontalOffset ||
            prev.displayId != next.displayId)) {
      await _dockCurrentTop(next);
    }
  }

  Future<void> saveModeReadingOverride({
    double? fontSize,
    double? sideMargin,
    double? lineHeight,
    bool? lineHeightEnabled,
    double? scrollSpeed,
  }) async {
    if (!state.supported ||
        !state.isInPrompterView ||
        state.mode == DesktopWindowMode.normal) {
      return;
    }
    await updateProfileForMode(
      state.mode,
      (p) => p.copyWith(
        fontSize: fontSize,
        sideMargin: sideMargin,
        lineHeight: lineHeight,
        lineHeightEnabled: lineHeightEnabled,
        scrollSpeed: scrollSpeed,
      ),
    );
  }

  Future<void> setGlobalHotkeysEnabled(bool enabled) async {
    if (!state.supported) return;
    await _ensureInitialized();
    final updated = state.prefs.copyWith(globalHotkeysEnabled: enabled);
    state = state.copyWith(prefs: updated);
    await _persist(updated);
    await _safeInvoke(
      enabled ? 'registerGlobalHotkeys' : 'unregisterGlobalHotkeys',
    );
  }

  Future<void> startWindowDrag() async {
    if (!state.supported) return;
    await _safeInvoke('startWindowDrag');
  }

  Future<void> setVisible(bool visible) async {
    if (!state.supported) return;
    final result = await _channel.invokeMethod<bool>('setVisible', {
      'visible': visible,
    });
    state = state.copyWith(visible: result ?? visible);
  }

  Future<void> toggleVisibility() async {
    if (!state.supported) return;
    final result = await _channel.invokeMethod<bool>('toggleVisibility');
    state = state.copyWith(visible: result ?? !state.visible);
  }

  Future<void> resetCurrentModeBounds() async {
    if (!state.supported) return;
    await _ensureInitialized();
    final targetMode = state.mode;
    final def = DesktopWindowProfile.defaultsFor(targetMode);
    final updated = state.prefs.copyWithModeProfile(targetMode, def);
    state = state.copyWith(prefs: updated);
    await _persist(updated);
    if (state.isInPrompterView) {
      await _applyModeToNative(targetMode, def);
    } else if (targetMode == DesktopWindowMode.normal) {
      await _applyNormalShell(def);
    }
  }

  Future<void> _saveLiveBoundsFor(DesktopWindowMode targetMode) async {
    final currentBounds = await _safeInvokeMap('getWindowBounds');
    if (currentBounds == null) return;
    final curProfile = state.prefs.profileFor(targetMode);
    final updatedProfile = targetMode == DesktopWindowMode.topDocked
        ? curProfile.copyWith(
            width: (currentBounds['width'] as num?)?.toDouble(),
            height: (currentBounds['height'] as num?)?.toDouble(),
            displayId: currentBounds['displayId']?.toString(),
          )
        : curProfile.copyWith(
            x: (currentBounds['x'] as num?)?.toDouble(),
            y: (currentBounds['y'] as num?)?.toDouble(),
            width: (currentBounds['width'] as num?)?.toDouble(),
            height: (currentBounds['height'] as num?)?.toDouble(),
            displayId: currentBounds['displayId']?.toString(),
          );
    final updatedPrefs =
        state.prefs.copyWithModeProfile(targetMode, updatedProfile);
    state = state.copyWith(prefs: updatedPrefs);
    await _persist(updatedPrefs);
  }

  Future<void> _applyNormalShell(DesktopWindowProfile normalProfile) async {
    _applyingMode = true;
    try {
      await _safeInvoke('setWindowStyle', {'mode': 'normal'});
      await _safeInvoke('setTransparentBackground', {'enabled': false});
      await _safeInvoke('setAlwaysOnTop', {'enabled': false});
      await _safeInvoke('setExcludeFromCapture', {'enabled': false});
      await _safeInvoke('setClickThrough', {'enabled': false});

      final safe = ensureVisibleBounds(
        profile: normalProfile,
        displays: state.displays,
      );
      await _safeInvoke('setWindowBounds', {
        'x': safe.x,
        'y': safe.y,
        'width': safe.width,
        'height': safe.height,
      });
    } finally {
      _applyingMode = false;
    }
  }

  Future<void> _applyModeToNative(
    DesktopWindowMode mode,
    DesktopWindowProfile profile,
  ) async {
    _applyingMode = true;
    try {
      await _safeInvoke('setWindowStyle', {'mode': mode.name});
      await _safeInvoke('setTransparentBackground', {
        'enabled': mode != DesktopWindowMode.normal,
      });
      await _safeInvoke('setAlwaysOnTop', {'enabled': profile.alwaysOnTop});
      await _safeInvoke('setExcludeFromCapture', {
        'enabled': profile.excludeFromCapture,
      });
      await _safeInvoke('setClickThrough', {'enabled': profile.clickThrough});

      if (mode == DesktopWindowMode.topDocked) {
        await _dockCurrentTop(profile);
      } else {
        final safe = ensureVisibleBounds(
          profile: profile,
          displays: state.displays,
        );
        await _safeInvoke('setWindowBounds', {
          'x': safe.x,
          'y': safe.y,
          'width': safe.width,
          'height': safe.height,
        });
      }
    } finally {
      _applyingMode = false;
    }
  }

  Future<void> _dockCurrentTop(DesktopWindowProfile profile) async {
    await _safeInvoke('dockToTop', {
      'displayId': profile.displayId,
      'width': profile.width,
      'height': profile.height,
      'notchAlignment': profile.notchAlignment.name,
      'horizontalOffset': profile.horizontalOffset,
    });
  }

  Future<void> _handleNativeCallback(MethodCall call) async {
    switch (call.method) {
      case 'onWindowBoundsChanged':
        if (_applyingMode || !state.initialized) return;
        final args = call.arguments as Map<dynamic, dynamic>?;
        if (args == null) return;
        final targetMode =
            state.isInPrompterView ? state.mode : DesktopWindowMode.normal;
        final cur = state.prefs.profileFor(targetMode);
        final nextW = (args['width'] as num?)?.toDouble() ?? cur.width;
        final nextH = (args['height'] as num?)?.toDouble() ?? cur.height;
        final nextX = (args['x'] as num?)?.toDouble() ?? cur.x;
        final nextY = (args['y'] as num?)?.toDouble() ?? cur.y;
        final nextDisplay =
            args['displayId']?.toString() ?? cur.displayId;

        final updatedProfile = targetMode == DesktopWindowMode.topDocked
            ? cur.copyWith(
                width: nextW,
                height: nextH,
                displayId: nextDisplay,
              )
            : cur.copyWith(
                x: nextX,
                y: nextY,
                width: nextW,
                height: nextH,
                displayId: nextDisplay,
              );
        final updatedPrefs = state.prefs.copyWithModeProfile(
          targetMode,
          updatedProfile,
        );
        state = state.copyWith(prefs: updatedPrefs);
        _schedulePersist(updatedPrefs);
        break;

      case 'onGlobalHotkey':
        final args = call.arguments as Map<dynamic, dynamic>?;
        final action = args?['action']?.toString();
        AppDiagnostics.instance.recordAction('hotkey', action ?? 'unknown');
        if (action == 'togglePlayPause') {
          ref.read(commandProvider.notifier).sendCommandToPrompter(
                CommandEvent(CommandAction.playPause, CommandSource.keybinding),
              );
        } else if (action == 'toggleClickThrough' && state.isInPrompterView) {
          await updateActiveProfile(
            (p) => p.copyWith(clickThrough: !p.clickThrough),
          );
        } else if (action == 'toggleVisibility') {
          await toggleVisibility();
        } else if (action == 'cycleWindowMode' && state.isInPrompterView) {
          await cycleMode();
        }
        break;
    }
  }

  void _schedulePersist(DesktopWindowPreferences prefs) {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), () {
      unawaited(_persist(prefs));
    });
  }

  Future<void> _persist(DesktopWindowPreferences prefs) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kDesktopWindowPrefsKey, prefs.encode());
  }

  Future<void> _safeInvoke(String method, [Map<String, dynamic>? args]) async {
    try {
      await _channel.invokeMethod<dynamic>(method, args);
    } catch (_) {
      // Gracefully ignore on unsupported platforms or during early startup.
    }
  }

  Future<Map<dynamic, dynamic>?> _safeInvokeMap(String method) async {
    try {
      return await _channel.invokeMethod<Map<dynamic, dynamic>>(method);
    } catch (_) {
      return null;
    }
  }
}

final desktopWindowProvider =
    NotifierProvider<DesktopWindowNotifier, DesktopWindowState>(
  DesktopWindowNotifier.new,
);
