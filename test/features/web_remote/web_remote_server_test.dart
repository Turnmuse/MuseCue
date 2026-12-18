import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:musecue/features/web_remote/server/web_remote_server.dart';

void main() {
  test('WebRemoteServer serves HTML page and relays WebSocket commands & scripts', () async {
    final server = WebRemoteServer();
    final receivedCommands = <String>[];
    String? syncedTitle;
    String? syncedText;

    server.onCommand = receivedCommands.add;
    server.onSyncScript = ({
      required String title,
      required String text,
      required bool createNew,
    }) async {
      syncedTitle = title;
      syncedText = text;
      return 'OK:$title';
    };
    server.stateBuilder = () => {
      'isPlaying': false,
      'scrollSpeed': 2.5,
      'fontSize': 48.0,
      'scriptTitle': 'Demo',
      'scriptText': 'Hello MuseCue',
    };

    server.logoPngBytes = Uint8List.fromList([137, 80, 78, 71]);
    final info = await server.start(preferredPort: 18765);
    expect(server.isRunning, isTrue);
    expect(info.port, greaterThan(0));

    // 1. Fetch HTML control panel & /logo.png over HTTP
    final httpClient = HttpClient();
    try {
      final req = await httpClient.get('127.0.0.1', info.port, '/');
      final res = await req.close();
      expect(res.statusCode, HttpStatus.ok);
      final body = await utf8.decoder.bind(res).join();
      expect(body, contains('MuseCue 局域网网页遥控'));

      final logoReq = await httpClient.get('127.0.0.1', info.port, '/logo.png');
      final logoRes = await logoReq.close();
      expect(logoRes.statusCode, HttpStatus.ok);
      await logoRes.drain<void>();
    } finally {
      httpClient.close(force: true);
    }

    // 2. Connect WebSocket, receive initial state, send command + script sync
    final ws = await WebSocket.connect('ws://127.0.0.1:${info.port}/ws');
    final incoming = <Map<String, dynamic>>[];
    final firstMsg = Completer<void>();
    final ackMsg = Completer<void>();

    ws.listen((raw) {
      final map = jsonDecode(raw as String) as Map<String, dynamic>;
      incoming.add(map);
      if (map['type'] == 'state' && !firstMsg.isCompleted) {
        firstMsg.complete();
      }
      if (map['type'] == 'ack' && !ackMsg.isCompleted) {
        ackMsg.complete();
      }
    });

    await firstMsg.future.timeout(const Duration(seconds: 3));
    expect(incoming.first['scriptTitle'], 'Demo');
    expect(server.clientCount, 1);

    ws.add(jsonEncode({'type': 'cmd', 'action': 'playPause'}));
    ws.add(jsonEncode({'type': 'cmd', 'action': 'scrollUp'}));
    ws.add(
      jsonEncode({
        'type': 'syncScript',
        'title': '新口播稿',
        'text': '大家好，今天测试电脑传稿。',
        'createNew': true,
      }),
    );

    await ackMsg.future.timeout(const Duration(seconds: 3));
    expect(receivedCommands, ['playPause', 'scrollUp']);
    expect(syncedTitle, '新口播稿');
    expect(syncedText, '大家好，今天测试电脑传稿。');

    await ws.close();
    await server.stop();
    expect(server.isRunning, isFalse);
    expect(server.clientCount, 0);

    // 3. Immediately restart on the exact same port (verifies shared/reuse + clean teardown)
    final restarted = await server.start(preferredPort: info.port);
    expect(restarted.port, info.port);
    await server.stop();
    expect(server.isRunning, isFalse);
  });
}
