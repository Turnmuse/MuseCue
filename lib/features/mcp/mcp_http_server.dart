import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:musecue_core/musecue_core.dart';

/// Local loopback-only MCP Streamable HTTP server (`127.0.0.1`).
/// Strictly refuses external network binding per security red line RL-09.
class McpHttpServer {
  HttpServer? _server;
  final McpJsonRpcHandler handler;

  McpHttpServer({required this.handler});

  bool get isRunning => _server != null;
  int? get port => _server?.port;
  String? get endpointUrl =>
      _server != null ? 'http://127.0.0.1:${_server!.port}/mcp' : null;

  Future<int> start({int preferredPort = 8766}) async {
    await stop();
    final server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      preferredPort,
      shared: false,
    );
    _server = server;
    server.listen(_handleRequest);
    return server.port;
  }

  static final ContentType _jsonUtf8 =
      ContentType('application', 'json', charset: 'utf-8');

  Future<void> _handleRequest(HttpRequest request) async {
    final res = request.response;
    res.headers.set('Access-Control-Allow-Origin', 'http://127.0.0.1');
    res.headers.set('Access-Control-Allow-Methods', 'GET, POST, DELETE, OPTIONS');
    res.headers.set('Access-Control-Allow-Headers', 'Content-Type');

    if (request.method == 'OPTIONS') {
      res.statusCode = HttpStatus.noContent;
      await res.close();
      return;
    }

    if (request.uri.path == '/health' && request.method == 'GET') {
      res
        ..statusCode = HttpStatus.ok
        ..headers.contentType = _jsonUtf8
        ..write(jsonEncode({
          'ok': true,
          'server': McpJsonRpcHandler.serverName,
          'version': McpJsonRpcHandler.serverVersion,
        }));
      await res.close();
      return;
    }

    if (request.uri.path == '/mcp' && request.method == 'DELETE') {
      res.statusCode = HttpStatus.noContent;
      await res.close();
      return;
    }

    if (request.uri.path == '/mcp' && request.method == 'GET') {
      res
        ..statusCode = HttpStatus.methodNotAllowed
        ..headers.set('Allow', 'POST, DELETE, OPTIONS')
        ..headers.contentType = _jsonUtf8
        ..write(jsonEncode({
          'error': 'SSE stream not enabled; send JSON-RPC requests via POST /mcp.',
        }));
      await res.close();
      return;
    }

    if (request.uri.path != '/mcp' || request.method != 'POST') {
      res
        ..statusCode = HttpStatus.notFound
        ..headers.contentType = _jsonUtf8
        ..write(jsonEncode({'error': 'Not found. Use POST /mcp or GET /health.'}));
      await res.close();
      return;
    }

    try {
      final rawBody = await utf8.decoder.bind(request).join();
      final decoded = jsonDecode(rawBody);
      if (decoded is! Map<String, dynamic>) {
        res
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = _jsonUtf8
          ..write(jsonEncode({
            'jsonrpc': '2.0',
            'id': null,
            'error': {'code': -32600, 'message': 'Expected JSON object'},
          }));
        await res.close();
        return;
      }

      final reply = await handler.handleRequest(decoded);
      if (reply == null) {
        res.statusCode = HttpStatus.accepted;
        await res.close();
        return;
      }

      res
        ..statusCode = HttpStatus.ok
        ..headers.contentType = _jsonUtf8
        ..write(jsonEncode(reply));
      await res.close();
    } catch (e) {
      res
        ..statusCode = HttpStatus.ok
        ..headers.contentType = _jsonUtf8
        ..write(jsonEncode({
          'jsonrpc': '2.0',
          'id': null,
          'error': {'code': -32700, 'message': 'Parse error: $e'},
        }));
      await res.close();
    }
  }

  Future<void> stop() async {
    final srv = _server;
    _server = null;
    if (srv != null) {
      await srv.close(force: true);
    }
  }
}
