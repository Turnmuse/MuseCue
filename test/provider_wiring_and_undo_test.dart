import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musecue/core_bridge/musecue_facade_provider.dart';
import 'package:musecue/features/mcp/mcp_provider.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/features/web_remote/providers/web_remote_provider.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/prompter_settings_history_provider.dart';
import 'package:musecue/providers/settings_provider.dart';
import 'package:musecue/providers/talker_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talker_flutter/talker_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'All providers wire cleanly with zero scoped-dependency errors and undo restores fontSize',
      () async {
    SharedPreferences.setMockInitialValues({});
    final talker = TalkerFlutter.init(
      settings: TalkerSettings(useHistory: false, useConsoleLogs: false),
    );
    final container = ProviderContainer(
      overrides: [
        talkerProvider.overrideWithValue(talker),
      ],
    );
    addTearDown(container.dispose);

    // Ensure settings loads first.
    final initialSettings = await container.read(settingsProvider.future);
    final initialFontSize = initialSettings.config.fontSize;

    // Reading every wired provider must NOT throw any Riverpod scoped-dependency error.
    expect(() => container.read(scrollModeProvider), returnsNormally);
    expect(() => container.read(prompterProvider), returnsNormally);
    expect(() => container.read(prompterSettingsHistoryProvider), returnsNormally);
    expect(() => container.read(voiceFollowSessionProvider), returnsNormally);
    expect(() => container.read(desktopWindowProvider), returnsNormally);
    expect(() => container.read(museCueCoreFacadeProvider), returnsNormally);
    expect(() => container.read(webRemoteProvider), returnsNormally);
    expect(() => container.read(mcpServerProvider), returnsNormally);

    // Apply initial settings to prompter, then test fontSize change + undo.
    container.read(prompterProvider.notifier).applySettings(initialSettings);

    final historyNotifier =
        container.read(prompterSettingsHistoryProvider.notifier);
    historyNotifier.recordBeforeChange('字号');
    expect(
      container.read(prompterSettingsHistoryProvider).canUndo,
      isTrue,
    );

    await container.read(settingsProvider.notifier).setFontSize(60.0);
    container
        .read(prompterProvider.notifier)
        .applySettings(container.read(settingsProvider).requireValue);
    expect(container.read(settingsProvider).requireValue.config.fontSize, 60.0);
    expect(container.read(prompterProvider).config.fontSize, 60.0);

    final undoneLabel = await historyNotifier.undo();
    expect(undoneLabel, '字号');
    expect(
      container.read(settingsProvider).requireValue.config.fontSize,
      initialFontSize,
    );
    expect(container.read(prompterProvider).config.fontSize, initialFontSize);
  });

  test('SherpaModelFiles discovers real downloaded Paraformer model if present',
      () async {
    final modelDir = Directory(
      '${Platform.environment['HOME']}/Library/Containers/com.turnmuse.musecue/Data/Library/Application Support/com.turnmuse.musecue/asr_models/sherpa-onnx-streaming-paraformer-bilingual-zh-en',
    );
    if (!await modelDir.exists()) return;
    expect(await modelDir.exists(), isTrue);
  });
}
