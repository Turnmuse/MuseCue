import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/core/app_diagnostics.dart';
import 'package:musecue/core_bridge/musecue_facade_provider.dart';
import 'package:musecue/features/web_remote/server/web_remote_server.dart';
import 'package:musecue/models/keybinding.dart';
import 'package:musecue/providers/commands_provider.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/script_provider.dart';

class WebRemoteState {
  final bool isRunning;
  final bool isBusy;
  final int? port;
  final List<String> urls;
  final int connectedClients;
  final String? lastCommandLabel;
  final String? errorMessage;

  const WebRemoteState({
    this.isRunning = false,
    this.isBusy = false,
    this.port,
    this.urls = const [],
    this.connectedClients = 0,
    this.lastCommandLabel,
    this.errorMessage,
  });

  String? get primaryUrl => urls.isNotEmpty ? urls.first : null;

  WebRemoteState copyWith({
    bool? isRunning,
    bool? isBusy,
    int? port,
    bool clearPort = false,
    List<String>? urls,
    int? connectedClients,
    String? lastCommandLabel,
    bool clearLastCommand = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return WebRemoteState(
      isRunning: isRunning ?? this.isRunning,
      isBusy: isBusy ?? this.isBusy,
      port: clearPort ? null : (port ?? this.port),
      urls: urls ?? this.urls,
      connectedClients: connectedClients ?? this.connectedClients,
      lastCommandLabel: clearLastCommand
          ? null
          : (lastCommandLabel ?? this.lastCommandLabel),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class WebRemoteNotifier extends Notifier<WebRemoteState> {
  final WebRemoteServer _server = WebRemoteServer();

  static const Map<String, (CommandAction, String)> _commandMap = {
    'playPause': (CommandAction.playPause, '播放 / 暂停'),
    'scrollUp': (CommandAction.scrollUp, '上滚一段'),
    'scrollDown': (CommandAction.scrollDown, '下滚一段'),
    'scrollUpSmall': (CommandAction.scrollUpSmall, '微调上滚'),
    'scrollDownSmall': (CommandAction.scrollDownSmall, '微调下滚'),
    'pageUp': (CommandAction.pageUp, '上翻半屏'),
    'pageDown': (CommandAction.pageDown, '下翻半屏'),
    'jumpStart': (CommandAction.jumpStart, '回到顶部'),
    'jumpEnd': (CommandAction.jumpEnd, '跳到底部'),
    'speedUp': (CommandAction.speedUp, '加速'),
    'speedDown': (CommandAction.speedDown, '减速'),
    'fontSizeUp': (CommandAction.fontSizeUp, '增大字号'),
    'fontSizeDown': (CommandAction.fontSizeDown, '减小字号'),
    'toggleControls': (CommandAction.toggleControls, '显隐菜单'),
  };

  @override
  WebRemoteState build() {
    _server.onCommand = _handleRemoteCommand;
    _server.onSyncScript = _handleRemoteScriptSync;
    _server.stateBuilder = _buildSnapshot;
    _server.onClientsChanged = (count) {
      state = state.copyWith(connectedClients: count);
    };
    _server.onUnexpectedClose = (reason) {
      state = WebRemoteState(
        isRunning: false,
        errorMessage: reason != null ? '局域网服务意外中断，可重新开启（$reason）' : null,
      );
    };

    // Push live prompter state changes to connected PC browsers.
    ref.listen(
      prompterProvider.select(
        (p) => (p.isPlaying, p.config.scrollSpeed, p.config.fontSize),
      ),
      (_, _) {
        if (_server.isRunning) {
          _server.broadcastState(_buildSnapshot());
        }
      },
    );

    ref.listen(scriptProvider.select((s) => (s.id, s.title, s.text)), (_, _) {
      if (_server.isRunning) {
        _server.broadcastState(_buildSnapshot(forceScriptSync: true));
      }
    });

    ref.onDispose(() {
      _server.onClientsChanged = null;
      _server.onUnexpectedClose = null;
      unawaited(_server.stop());
    });

    return const WebRemoteState();
  }

  Map<String, dynamic> _buildSnapshot({bool forceScriptSync = false}) {
    final prompter = ref.read(prompterProvider);
    final script = ref.read(scriptProvider);
    return {
      'isPlaying': prompter.isPlaying,
      'scrollSpeed': prompter.config.scrollSpeed,
      'fontSize': prompter.config.fontSize,
      'scriptTitle': script.title ?? '',
      'scriptText': script.text,
      'forceScriptSync': forceScriptSync,
    };
  }

  void _handleRemoteCommand(String actionName) {
    final entry = _commandMap[actionName];
    if (entry == null) return;
    final (action, label) = entry;

    ref
        .read(commandProvider.notifier)
        .sendCommandToPrompter(CommandEvent(action, CommandSource.keybinding));
    state = state.copyWith(lastCommandLabel: label);
  }

  Future<String> _handleRemoteScriptSync({
    required String title,
    required String text,
    required bool createNew,
  }) async {
    final effectiveTitle = title.trim().isNotEmpty
        ? title.trim()
        : (text.trim().isNotEmpty
              ? text.trim().split('\n').first.trim().substring(
                  0,
                  text.trim().split('\n').first.trim().length.clamp(0, 24),
                )
              : '遥控端同步稿件');

    final facade = ref.read(museCueCoreFacadeProvider);
    final current = ref.read(scriptProvider);

    if (createNew || current.id == null) {
      await facade.createScript(
        title: effectiveTitle,
        text: text,
        loadImmediately: true,
      );
      state = state.copyWith(lastCommandLabel: '新建稿件：$effectiveTitle');
      return '已在提词器新建并加载：$effectiveTitle';
    } else {
      await facade.updateScript(
        scriptId: current.id!,
        title: effectiveTitle,
        text: text,
      );
      state = state.copyWith(lastCommandLabel: '更新稿件：$effectiveTitle');
      return '已更新当前稿件：$effectiveTitle';
    }
  }

  Future<void> start() async {
    if (state.isBusy || state.isRunning) return;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      if (_server.logoPngBytes == null) {
        try {
          final data = await rootBundle.load(
            'assets/images/musecue_logo_transparent_white.png',
          );
          _server.logoPngBytes = data.buffer.asUint8List();
        } catch (_) {}
      }
      final res = await _server.start();
      AppDiagnostics.instance.recordAction(
        'web_remote',
        'started',
        {'port': res.port},
      );
      state = state.copyWith(
        isRunning: true,
        isBusy: false,
        port: res.port,
        urls: res.urls,
        connectedClients: _server.clientCount,
        clearError: true,
      );
    } catch (e) {
      AppDiagnostics.instance.recordWarning('web_remote', 'start_failed: $e');
      state = state.copyWith(
        isRunning: false,
        isBusy: false,
        errorMessage: '启动局域网服务失败：$e',
      );
    }
  }

  Future<void> stop() async {
    if (state.isBusy) return;
    state = state.copyWith(isBusy: true);
    await _server.stop();
    AppDiagnostics.instance.recordAction('web_remote', 'stopped');
    state = const WebRemoteState();
  }

  Future<void> toggle() async {
    if (state.isRunning) {
      await stop();
    } else {
      await start();
    }
  }
}

final webRemoteProvider = NotifierProvider<WebRemoteNotifier, WebRemoteState>(
  WebRemoteNotifier.new,
  dependencies: [museCueCoreFacadeProvider],
);
