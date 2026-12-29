import 'dart:convert';
import 'dart:io';

/// Lightweight stdio-to-loopback-HTTP MCP bridge for AI clients that speak
/// stdio JSON-RPC (e.g., Claude Desktop, Cursor, Antigravity).
///
/// Usage:
///   dart run bin/musecue_mcp_bridge.dart [--port 8766]
Future<void> main(List<String> args) async {
  var port = 8766;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--port' && i + 1 < args.length) {
      port = int.tryParse(args[i + 1]) ?? port;
    }
  }

  final endpoint = Uri.parse('http://127.0.0.1:$port/mcp');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);

  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;

    Map<String, dynamic>? decoded;
    try {
      final obj = jsonDecode(trimmed);
      if (obj is Map<String, dynamic>) decoded = obj;
    } catch (_) {
      continue;
    }
    if (decoded == null) continue;

    final hasId = decoded.containsKey('id') && decoded['id'] != null;
    try {
      final req = await client.postUrl(endpoint);
      req.headers.contentType = ContentType.json;
      req.write(trimmed);
      final res = await req.close();
      final body = await utf8.decoder.bind(res).join();
      if (hasId && body.trim().isNotEmpty) {
        stdout.writeln(body.trim());
      }
    } catch (e) {
      if (hasId) {
        stdout.writeln(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': decoded['id'],
            'error': {
              'code': -32000,
              'message':
                  'MuseCue desktop app MCP server not reachable at $endpoint ($e). Please open MuseCue and enable AI/MCP control in Settings.',
            },
          }),
        );
      }
    }
  }

  client.close(force: true);
}
