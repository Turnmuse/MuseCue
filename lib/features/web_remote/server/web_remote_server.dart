import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:musecue/features/web_remote/server/web_remote_html.dart';

typedef WebRemoteCommandCallback = void Function(String actionName);
typedef WebRemoteScriptSyncCallback =
    Future<String> Function({
      required String title,
      required String text,
      required bool createNew,
    });
typedef WebRemoteStateBuilder = Map<String, dynamic> Function();
typedef WebRemoteClientsChangedCallback = void Function(int count);
typedef WebRemoteClosedCallback = void Function(String? reason);

/// Lightweight, zero-dependency LAN HTTP + WebSocket server for remote
/// keyboard control and script pushing from any desktop/mobile browser.
class WebRemoteServer {
  HttpServer? _server;
  final Set<WebSocket> _clients = {};
  int? _port;
  Uint8List? logoPngBytes;
  bool _stoppingIntentionally = false;

  WebRemoteCommandCallback? onCommand;
  WebRemoteScriptSyncCallback? onSyncScript;
  WebRemoteStateBuilder? stateBuilder;
  WebRemoteClientsChangedCallback? onClientsChanged;
  WebRemoteClosedCallback? onUnexpectedClose;

  bool get isRunning => _server != null;
  int? get port => _port;
  int get clientCount => _clients.length;

  Future<({int port, List<String> urls})> start({
    int preferredPort = 8765,
  }) async {
    await stop();

    HttpServer? bound;
    for (var p = preferredPort; p < preferredPort + 10; p++) {
      try {
        bound = await HttpServer.bind(
          InternetAddress.anyIPv4,
          p,
          shared: true,
        );
        break;
      } on SocketException {
        continue;
      }
    }
    final server =
        bound ??
        await HttpServer.bind(InternetAddress.anyIPv4, 0, shared: true);
    final serverPort = server.port;

    _stoppingIntentionally = false;
    _server = server;
    _port = serverPort;
    server.listen(
      _handleRequest,
      onError: (Object err) {
        if (!_stoppingIntentionally) {
          unawaited(_handleUnexpectedFailure(err.toString()));
        }
      },
      onDone: () {
        if (!_stoppingIntentionally && _server == server) {
          unawaited(_handleUnexpectedFailure(null));
        }
      },
    );

    final ips = await _discoverLanIps();
    final urls = ips.isEmpty
        ? ['http://127.0.0.1:$serverPort']
        : ips.map((ip) => 'http://$ip:$serverPort').toList();

    return (port: serverPort, urls: urls);
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final path = request.uri.path;
      if (path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
        final socket = await WebSocketTransformer.upgrade(request);
        _registerClient(socket);
        return;
      }

      if (path == '/' || path == '/index.html') {
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType('text', 'html', charset: 'utf-8')
          ..headers.set('Cache-Control', 'no-store')
          ..write(kMuseCueWebRemoteHtml);
        await request.response.close();
        return;
      }

      if (path == '/logo.png' && logoPngBytes != null) {
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType('image', 'png')
          ..headers.set('Cache-Control', 'public, max-age=3600')
          ..add(logoPngBytes!);
        await request.response.close();
        return;
      }

      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    } catch (_) {
      try {
        await request.response.close();
      } catch (_) {}
    }
  }

  void _registerClient(WebSocket socket) {
    // Heartbeat cleans up half-open / sleeping PC sockets automatically.
    socket.pingInterval = const Duration(seconds: 15);
    _clients.add(socket);
    onClientsChanged?.call(_clients.length);

    // Send initial prompter + script snapshot immediately on connect.
    final initialState = stateBuilder?.call();
    if (initialState != null) {
      _safeSend(socket, jsonEncode({'type': 'state', ...initialState}));
    }

    socket.listen(
      (raw) => _handleMessage(socket, raw),
      onDone: () => _unregisterClient(socket),
      onError: (_) => _unregisterClient(socket),
      cancelOnError: true,
    );
  }

  void _unregisterClient(WebSocket socket) {
    if (_clients.remove(socket)) {
      onClientsChanged?.call(_clients.length);
    }
    try {
      socket.close();
    } catch (_) {}
  }

  Future<void> _handleMessage(WebSocket socket, dynamic raw) async {
    if (raw is! String) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final type = decoded['type'];
      if (type == 'cmd') {
        final action = decoded['action'];
        if (action is String && action.isNotEmpty) {
          onCommand?.call(action);
        }
      } else if (type == 'syncScript') {
        final title = (decoded['title'] as String?) ?? '';
        final text = (decoded['text'] as String?) ?? '';
        final createNew = decoded['createNew'] == true;
        final ackMsg =
            await onSyncScript?.call(
              title: title,
              text: text,
              createNew: createNew,
            ) ??
            '已同步到提词器';
        _safeSend(socket, jsonEncode({'type': 'ack', 'message': ackMsg}));
      }
    } catch (_) {}
  }

  void broadcastState(Map<String, dynamic> statePayload) {
    if (_clients.isEmpty) return;
    final encoded = jsonEncode({'type': 'state', ...statePayload});
    for (final client in List<WebSocket>.from(_clients)) {
      _safeSend(client, encoded);
    }
  }

  void _safeSend(WebSocket socket, String data) {
    try {
      if (socket.readyState == WebSocket.open) {
        socket.add(data);
      }
    } catch (_) {}
  }

  Future<void> _handleUnexpectedFailure(String? reason) async {
    await stop();
    onUnexpectedClose?.call(reason);
  }

  Future<void> stop() async {
    _stoppingIntentionally = true;
    final clientsSnapshot = List<WebSocket>.from(_clients);
    _clients.clear();
    for (final client in clientsSnapshot) {
      try {
        await client.close();
      } catch (_) {}
    }
    onClientsChanged?.call(0);

    final srv = _server;
    _server = null;
    _port = null;
    if (srv != null) {
      try {
        await srv.close(force: true);
      } catch (_) {}
    }
  }

  /// Discovers LAN IPv4 addresses sorted with private Wi-Fi subnets first.
  static Future<List<String>> _discoverLanIps() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      final candidates = <String>[];
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && addr.address.isNotEmpty) {
            candidates.add(addr.address);
          }
        }
      }

      int priority(String ip) {
        if (ip.startsWith('192.168.')) return 0;
        if (ip.startsWith('10.')) return 1;
        if (ip.startsWith('172.')) return 2;
        return 3;
      }

      candidates.sort((a, b) => priority(a).compareTo(priority(b)));
      return candidates.toSet().toList();
    } catch (_) {
      return const [];
    }
  }
}
