import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/features/voice_follow/models/scroll_mode.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/settings_provider.dart';

class PrompterSettingsSnapshot {
  final SettingsState settings;
  final DesktopWindowMode? desktopMode;
  final DesktopWindowProfile? desktopProfile;
  final PrompterScrollMode scrollMode;
  final String label;
  final DateTime timestamp;

  const PrompterSettingsSnapshot({
    required this.settings,
    this.desktopMode,
    this.desktopProfile,
    required this.scrollMode,
    required this.label,
    required this.timestamp,
  });
}

class PrompterSettingsHistoryState {
  final List<PrompterSettingsSnapshot> undoStack;

  const PrompterSettingsHistoryState({this.undoStack = const []});

  bool get canUndo => undoStack.isNotEmpty;
  String? get lastUndoLabel => undoStack.isNotEmpty ? undoStack.last.label : null;
}

/// Manages undo history for live teleprompter parameter adjustments across
/// Display, Text, Scroll, and desktop window controls.
class PrompterSettingsHistoryNotifier
    extends Notifier<PrompterSettingsHistoryState> {
  static const int _maxSnapshots = 30;
  static const Duration _coalesceWindow = Duration(milliseconds: 700);

  @override
  PrompterSettingsHistoryState build() => const PrompterSettingsHistoryState();

  /// Captures current settings before applying a user adjustment.
  /// Consecutive slider ticks with the same [label] within 700ms coalesce into
  /// a single undo entry.
  void recordBeforeChange(String label) {
    final settings = ref.read(settingsProvider).value;
    if (settings == null) return;

    final now = DateTime.now();
    if (state.undoStack.isNotEmpty) {
      final last = state.undoStack.last;
      if (last.label == label &&
          now.difference(last.timestamp) < _coalesceWindow) {
        return;
      }
    }

    final isDesktop = PlatformCapabilities.supportsDesktopWindowControls;
    final desktopWin = isDesktop ? ref.read(desktopWindowProvider) : null;

    final snapshot = PrompterSettingsSnapshot(
      settings: settings,
      desktopMode: desktopWin?.mode,
      desktopProfile: desktopWin?.activeProfile,
      scrollMode: ref.read(scrollModeProvider),
      label: label,
      timestamp: now,
    );

    final next = [...state.undoStack, snapshot];
    final trimmed = next.length > _maxSnapshots
        ? next.sublist(next.length - _maxSnapshots)
        : next;
    state = PrompterSettingsHistoryState(undoStack: trimmed);
  }

  Future<String?> undo() async {
    if (state.undoStack.isEmpty) return null;
    final snapshot = state.undoStack.last;
    state = PrompterSettingsHistoryState(
      undoStack: state.undoStack.sublist(0, state.undoStack.length - 1),
    );

    await ref.read(settingsProvider.notifier).loadSettings(snapshot.settings);
    ref.read(prompterProvider.notifier).applySettings(snapshot.settings);

    if (ref.read(scrollModeProvider) != snapshot.scrollMode) {
      await ref.read(scrollModeProvider.notifier).setMode(snapshot.scrollMode);
    }

    if (PlatformCapabilities.supportsDesktopWindowControls &&
        snapshot.desktopMode != null &&
        snapshot.desktopProfile != null) {
      final winNotifier = ref.read(desktopWindowProvider.notifier);
      final targetMode = snapshot.desktopMode!;
      if (ref.read(desktopWindowProvider).mode != targetMode) {
        await winNotifier.setMode(targetMode);
      }
      await winNotifier.updateProfileForMode(
        targetMode,
        (_) => snapshot.desktopProfile!,
      );
      final p = snapshot.desktopProfile!;
      if (targetMode != DesktopWindowMode.normal) {
        final prompterNotifier = ref.read(prompterProvider.notifier);
        final cur = ref.read(prompterProvider).config;
        if (p.fontSize != null) {
          prompterNotifier.setFontSize(p.fontSize!);
        }
        if (p.sideMargin != null) prompterNotifier.setSideMargin(p.sideMargin!);
        if (p.lineHeight != null) prompterNotifier.setLineHeight(p.lineHeight!);
        if (p.lineHeightEnabled != null &&
            p.lineHeightEnabled! != cur.lineHeightEnabled) {
          prompterNotifier.toggleLineHeightEnabled();
        }
        if (p.scrollSpeed != null) prompterNotifier.setSpeed(p.scrollSpeed!);
      }
    }

    return snapshot.label;
  }

  void clear() {
    if (state.undoStack.isEmpty) return;
    state = const PrompterSettingsHistoryState();
  }
}

final prompterSettingsHistoryProvider = NotifierProvider<
    PrompterSettingsHistoryNotifier, PrompterSettingsHistoryState>(
  PrompterSettingsHistoryNotifier.new,
  dependencies: [settingsProvider, scrollModeProvider],
);
