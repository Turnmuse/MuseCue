import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/core_bridge/prompter_scroll_bridge.dart';
import 'package:musecue/features/voice_follow/models/scroll_mode.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/models/keybinding.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/providers/commands_provider.dart';
import 'package:musecue/providers/current_chapter_provider.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/router_provider.dart';
import 'package:musecue/providers/script_provider.dart';
import 'package:musecue/providers/settings_provider.dart';
import 'package:musecue/services/script_service.dart';
import 'package:musecue_core/musecue_core.dart';

/// Concrete [MuseCueCoreFacade] implementation wired to MuseCue's live
/// Riverpod state, Drift database, shared scroll bridge, and desktop window.
class RiverpodMuseCueCoreFacade implements MuseCueCoreFacade {
  final Ref ref;

  const RiverpodMuseCueCoreFacade(this.ref);

  Future<dynamic> _requireScriptRow(int scriptId) async {
    try {
      return await ref.read(scriptServiceProvider.notifier).loadScript(scriptId);
    } catch (_) {
      throw StateError('Script $scriptId not found.');
    }
  }

  @override
  Future<List<CoreScriptSummary>> listScripts({String? query}) async {
    final items =
        await ref.read(scriptServiceProvider.notifier).getScripts().first;
    final q = query?.trim().toLowerCase() ?? '';
    return items
        .where(
          (s) =>
              q.isEmpty ||
              s.title.toLowerCase().contains(q) ||
              s.preview.toLowerCase().contains(q),
        )
        .map(
          (s) => CoreScriptSummary(
            id: s.id,
            title: s.title,
            preview: s.preview,
            createdAt: s.createdAt,
          ),
        )
        .toList();
  }

  @override
  Future<CoreScriptDetail> getScript(int scriptId) async {
    final row = await _requireScriptRow(scriptId);
    return CoreScriptDetail(
      id: row.id as int,
      title: row.title as String,
      text: row.scriptText as String,
      scrollPosition: row.scrollPosition as double?,
      createdAt: row.createdAt as DateTime,
    );
  }

  @override
  Future<CoreScriptDetail> createScript({
    required String title,
    required String text,
    bool loadImmediately = false,
  }) async {
    final service = ref.read(scriptServiceProvider.notifier);
    final newId = await service.saveAsNew(
      ScriptState(
        id: null,
        title: title.trim().isNotEmpty ? title.trim() : 'AI 创建稿件',
        text: text,
        isSaved: true,
        scrollPosition: 0.0,
        ephemeral: false,
      ),
    );
    if (loadImmediately) {
      await loadScript(newId);
    }
    return getScript(newId);
  }

  @override
  Future<CoreScriptDetail> updateScript({
    required int scriptId,
    String? title,
    String? text,
  }) async {
    final service = ref.read(scriptServiceProvider.notifier);
    final existing = await _requireScriptRow(scriptId);
    final updatedState = ScriptState(
      id: existing.id as int,
      title: title ?? (existing.title as String),
      text: text ?? (existing.scriptText as String),
      isSaved: true,
      scrollPosition: existing.scrollPosition as double?,
      ephemeral: false,
    );
    await service.save(updatedState);

    final activeScript = ref.read(scriptProvider);
    if (activeScript.id == scriptId) {
      final reloaded = await service.loadScript(scriptId);
      ref.read(scriptProvider.notifier).loadScript(reloaded);
    }
    return getScript(scriptId);
  }

  @override
  Future<void> deleteScript(int scriptId) async {
    final service = ref.read(scriptServiceProvider.notifier);
    await service.deleteScript(scriptId);
    if (ref.read(scriptProvider).id == scriptId) {
      ref.invalidate(scriptProvider);
    }
  }

  @override
  Future<CorePrompterSnapshot> loadScript(int scriptId) async {
    final row = await _requireScriptRow(scriptId);
    ref.read(scriptProvider.notifier).loadScript(row);

    final router = ref.read(museCueRouterProvider);
    final location = router.state.uri.path;
    if (location != '/teleprompter') {
      router.push('/teleprompter');
    }
    return getPrompterSnapshot();
  }

  @override
  Future<CorePrompterSnapshot> controlPrompter(String action) async {
    final prompterNotifier = ref.read(prompterProvider.notifier);
    final cmd = ref.read(commandProvider.notifier);

    switch (action) {
      case 'play':
        if (!ref.read(prompterProvider).isPlaying) {
          prompterNotifier.togglePlayPause();
        }
        break;
      case 'pause':
        if (ref.read(prompterProvider).isPlaying) {
          prompterNotifier.togglePlayPause();
        }
        break;
      case 'toggle':
        cmd.sendCommandToPrompter(
          CommandEvent(CommandAction.playPause, CommandSource.remote),
        );
        break;
      case 'jumpStart':
        cmd.sendCommandToPrompter(
          CommandEvent(CommandAction.jumpStart, CommandSource.remote),
        );
        break;
      case 'jumpEnd':
        cmd.sendCommandToPrompter(
          CommandEvent(CommandAction.jumpEnd, CommandSource.remote),
        );
        break;
      case 'scrollUp':
        cmd.sendCommandToPrompter(
          CommandEvent(CommandAction.scrollUp, CommandSource.remote),
        );
        break;
      case 'scrollDown':
        cmd.sendCommandToPrompter(
          CommandEvent(CommandAction.scrollDown, CommandSource.remote),
        );
        break;
      case 'pageUp':
        cmd.sendCommandToPrompter(
          CommandEvent(CommandAction.pageUp, CommandSource.remote),
        );
        break;
      case 'pageDown':
        cmd.sendCommandToPrompter(
          CommandEvent(CommandAction.pageDown, CommandSource.remote),
        );
        break;
      default:
        throw ArgumentError('Unsupported prompter action: $action');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return getPrompterSnapshot();
  }

  @override
  Future<CorePrompterSnapshot> scrollPrompter(CoreScrollRequest request) async {
    if (!ref.read(prompterScrollBridgeProvider).isAttached) {
      throw StateError(
        'Prompter screen is not open; call load_script first before scrolling.',
      );
    }
    ref.read(prompterScrollBridgeProvider.notifier).requestScroll(request);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    return getPrompterSnapshot();
  }

  @override
  Future<CorePrompterSnapshot> updatePrompterSettings(
    CorePrompterSettingsPatch patch,
  ) async {
    final settingsNotifier = ref.read(settingsProvider.notifier);
    final prompterNotifier = ref.read(prompterProvider.notifier);

    if (patch.scrollSpeed != null) {
      await settingsNotifier.setScrollSpeed(patch.scrollSpeed!);
      prompterNotifier.setSpeed(patch.scrollSpeed!);
    }
    if (patch.fontSize != null) {
      await settingsNotifier.setFontSize(patch.fontSize!);
      prompterNotifier.setFontSize(patch.fontSize!);
    }
    if (patch.sideMargin != null) {
      await settingsNotifier.setSideMargin(patch.sideMargin!);
      prompterNotifier.setSideMargin(patch.sideMargin!);
    }
    if (patch.lineHeightEnabled != null) {
      await settingsNotifier.setLineHeightEnabled(patch.lineHeightEnabled!);
      if (ref.read(prompterProvider).config.lineHeightEnabled !=
          patch.lineHeightEnabled!) {
        prompterNotifier.toggleLineHeightEnabled();
      }
    }
    if (patch.lineHeight != null) {
      await settingsNotifier.setLineHeight(patch.lineHeight!);
      prompterNotifier.setLineHeight(patch.lineHeight!);
    }
    if (patch.mirroredX != null) {
      await settingsNotifier.setMirroredX(patch.mirroredX!);
      if (ref.read(prompterProvider).config.mirroredX != patch.mirroredX!) {
        prompterNotifier.toggleMirroredX();
      }
    }
    if (patch.mirroredY != null) {
      await settingsNotifier.setMirroredY(patch.mirroredY!);
      if (ref.read(prompterProvider).config.mirroredY != patch.mirroredY!) {
        prompterNotifier.toggleMirroredY();
      }
    }
    if (patch.showCurrentChapter != null) {
      await settingsNotifier.setShowCurrentChapter(patch.showCurrentChapter!);
      if (ref.read(prompterProvider).config.showCurrentChapter !=
          patch.showCurrentChapter!) {
        prompterNotifier.toggleCurrentChapterEnabled();
      }
    }
    if (patch.scrollMode != null) {
      final mode = switch (patch.scrollMode) {
        'constant' || 'autoScroll' => PrompterScrollMode.autoScroll,
        'voiceVolume' => PrompterScrollMode.voiceVolume,
        'voiceFollow' => PrompterScrollMode.voiceFollow,
        _ => null,
      };
      if (mode != null) {
        await ref.read(scrollModeProvider.notifier).setMode(mode);
      }
    }

    return getPrompterSnapshot();
  }

  @override
  CorePrompterSnapshot getPrompterSnapshot() {
    final script = ref.read(scriptProvider);
    final prompter = ref.read(prompterProvider);
    final scroll = ref.read(prompterScrollBridgeProvider);
    final scrollMode = ref.read(scrollModeProvider);
    final chapter = ref.read(currentChapterProvider);

    return CorePrompterSnapshot(
      scriptId: script.id,
      title: script.title,
      isPlaying: prompter.isPlaying,
      scrollOffset: scroll.offset,
      maxScrollExtent: scroll.maxScrollExtent,
      scrollProgress: scroll.progress,
      scrollSpeed: prompter.config.scrollSpeed,
      fontSize: prompter.config.fontSize,
      sideMargin: prompter.config.sideMargin,
      scrollMode: scrollMode.name,
      currentChapter: chapter?.chapterText,
    );
  }

  @override
  CoreWindowSnapshot getWindowSnapshot() {
    final win = ref.read(desktopWindowProvider);
    final profile = win.activeProfile;
    return CoreWindowSnapshot(
      supported: win.supported,
      mode: win.mode.name,
      backgroundOpacity: profile.backgroundOpacity,
      alwaysOnTop: profile.alwaysOnTop,
      excludeFromCapture: profile.excludeFromCapture,
      clickThrough: profile.clickThrough,
      notchAlignment: win.supported ? profile.notchAlignment.name : null,
      visible: win.visible,
    );
  }

  @override
  Future<CoreWindowSnapshot> setWindowMode(String mode) async {
    final target = DesktopWindowMode.values.firstWhere(
      (m) => m.name == mode,
      orElse: () => throw ArgumentError('Invalid window mode: $mode'),
    );
    await ref.read(desktopWindowProvider.notifier).setMode(target);

    // If a script is already loaded and AI selects an overlay mode, jump to
    // the teleprompter so the user immediately sees the floating/docked window.
    final win = ref.read(desktopWindowProvider);
    if (target != DesktopWindowMode.normal &&
        !win.isInPrompterView &&
        ref.read(scriptProvider).id != null) {
      final router = ref.read(museCueRouterProvider);
      if (router.state.uri.path != '/teleprompter') {
        router.push('/teleprompter');
      }
    }
    return getWindowSnapshot();
  }

  @override
  Future<CoreWindowSnapshot> updateWindowOptions(
    CoreWindowOptionsPatch patch,
  ) async {
    final notifier = ref.read(desktopWindowProvider.notifier);
    if (patch.visible != null) {
      await notifier.setVisible(patch.visible!);
    }
    await notifier.updateActiveProfile((p) {
      final notch = patch.notchAlignment != null
          ? NotchAlignment.values.firstWhere(
              (n) => n.name == patch.notchAlignment,
              orElse: () => p.notchAlignment,
            )
          : p.notchAlignment;
      return p.copyWith(
        backgroundOpacity: patch.backgroundOpacity,
        alwaysOnTop: patch.alwaysOnTop,
        excludeFromCapture: patch.excludeFromCapture,
        clickThrough: patch.clickThrough,
        notchAlignment: notch,
      );
    });
    return getWindowSnapshot();
  }
}

final museCueCoreFacadeProvider = Provider<MuseCueCoreFacade>(
  (ref) => RiverpodMuseCueCoreFacade(ref),
  dependencies: [settingsProvider, museCueRouterProvider, scrollModeProvider],
);
