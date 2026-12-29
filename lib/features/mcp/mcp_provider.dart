import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/core/app_diagnostics.dart';
import 'package:musecue/core_bridge/musecue_facade_provider.dart';
import 'package:musecue/features/mcp/mcp_http_server.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue_core/musecue_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kMcpAutoStartKey = 'mcp_server_auto_start';
const _kMcpPortKey = 'mcp_server_port';

class McpToolLogEntry {
  final DateTime timestamp;
  final String toolName;
  final Map<String, dynamic> args;
  final bool ok;
  final String? error;

  const McpToolLogEntry({
    required this.timestamp,
    required this.toolName,
    required this.args,
    required this.ok,
    this.error,
  });
}

class McpServerState {
  final bool isRunning;
  final bool isBusy;
  final int port;
  final String? errorMessage;
  final List<McpToolLogEntry> recentCalls;

  const McpServerState({
    this.isRunning = false,
    this.isBusy = false,
    this.port = 8766,
    this.errorMessage,
    this.recentCalls = const [],
  });

  String get endpointUrl => 'http://127.0.0.1:$port/mcp';

  McpServerState copyWith({
    bool? isRunning,
    bool? isBusy,
    int? port,
    String? errorMessage,
    bool clearError = false,
    List<McpToolLogEntry>? recentCalls,
  }) {
    return McpServerState(
      isRunning: isRunning ?? this.isRunning,
      isBusy: isBusy ?? this.isBusy,
      port: port ?? this.port,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      recentCalls: recentCalls ?? this.recentCalls,
    );
  }
}

class McpServerNotifier extends Notifier<McpServerState> {
  McpHttpServer? _server;

  @override
  McpServerState build() {
    ref.onDispose(() {
      unawaited(_server?.stop());
    });
    if (PlatformCapabilities.supportsMcpServer) {
      unawaited(_loadAndMaybeStart());
    }
    return const McpServerState();
  }

  Future<void> _loadAndMaybeStart() async {
    final sp = await SharedPreferences.getInstance();
    final port = sp.getInt(_kMcpPortKey) ?? 8766;
    final autoStart = sp.getBool(_kMcpAutoStartKey) ?? true;
    state = state.copyWith(port: port);
    if (autoStart) {
      await start(port: port);
    }
  }

  Future<void> start({int? port}) async {
    if (!PlatformCapabilities.supportsMcpServer) return;
    final targetPort = port ?? state.port;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final facade = ref.read(museCueCoreFacadeProvider);
      final handler = McpJsonRpcHandler(
        facade: facade,
        onToolInvoked: (name, args, ok, error) {
          AppDiagnostics.instance.recordAction(
            'mcp',
            name,
            {'ok': ok, if (error != null) 'error': error},
          );
          final entry = McpToolLogEntry(
            timestamp: DateTime.now(),
            toolName: name,
            args: args,
            ok: ok,
            error: error,
          );
          final updated = [entry, ...state.recentCalls].take(30).toList();
          state = state.copyWith(recentCalls: updated);
        },
      );
      await _server?.stop();
      final server = McpHttpServer(handler: handler);
      _server = server;
      final boundPort = await server.start(preferredPort: targetPort);
      final sp = await SharedPreferences.getInstance();
      await sp.setInt(_kMcpPortKey, boundPort);
      await sp.setBool(_kMcpAutoStartKey, true);
      state = state.copyWith(
        isRunning: true,
        isBusy: false,
        port: boundPort,
        clearError: true,
      );
      AppDiagnostics.instance.recordAction('mcp', 'server_started', {'port': boundPort});
    } catch (e) {
      AppDiagnostics.instance.recordWarning('mcp', 'server_start_failed: $e');
      state = state.copyWith(
        isRunning: false,
        isBusy: false,
        errorMessage: '启动失败：$e',
      );
    }
  }

  Future<void> stop() async {
    state = state.copyWith(isBusy: true);
    await _server?.stop();
    AppDiagnostics.instance.recordAction('mcp', 'server_stopped');
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kMcpAutoStartKey, false);
    state = state.copyWith(isRunning: false, isBusy: false);
  }

  Future<void> toggle() async {
    if (state.isRunning) {
      await stop();
    } else {
      await start();
    }
  }

  void clearLogs() {
    state = state.copyWith(recentCalls: const []);
  }
}

final mcpServerProvider = NotifierProvider<McpServerNotifier, McpServerState>(
  McpServerNotifier.new,
  dependencies: [museCueCoreFacadeProvider],
);
