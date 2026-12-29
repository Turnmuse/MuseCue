import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:musecue_core/musecue_core.dart';
import 'package:test/test.dart';

class _FakeFacade implements MuseCueCoreFacade {
  final Map<int, CoreScriptDetail> _scripts = {};
  int _nextId = 1;
  CorePrompterSnapshot _prompter = const CorePrompterSnapshot(
    scriptId: null,
    title: null,
    isPlaying: false,
    scrollOffset: 0,
    maxScrollExtent: 1000,
    scrollProgress: 0,
    scrollSpeed: 1.0,
    fontSize: 40,
    sideMargin: 10,
    scrollMode: 'voiceFollow',
  );
  CoreWindowSnapshot _window = const CoreWindowSnapshot(
    supported: true,
    mode: 'normal',
    backgroundOpacity: 1.0,
  );

  @override
  Future<CoreScriptDetail> createScript({
    required String title,
    required String text,
    bool loadImmediately = false,
  }) async {
    final id = _nextId++;
    final detail = CoreScriptDetail(
      id: id,
      title: title,
      text: text,
      createdAt: DateTime.utc(2026, 12, 29),
    );
    _scripts[id] = detail;
    if (loadImmediately) {
      await loadScript(id);
    }
    return detail;
  }

  @override
  Future<void> deleteScript(int scriptId) async {
    _scripts.remove(scriptId);
  }

  @override
  Future<CoreScriptDetail> getScript(int scriptId) async => _scripts[scriptId]!;

  @override
  CorePrompterSnapshot getPrompterSnapshot() => _prompter;

  @override
  CoreWindowSnapshot getWindowSnapshot() => _window;

  @override
  Future<List<CoreScriptSummary>> listScripts({String? query}) async {
    return _scripts.values
        .where((s) => query == null || s.title.contains(query))
        .map(
          (s) => CoreScriptSummary(
            id: s.id,
            title: s.title,
            preview: s.text,
            createdAt: s.createdAt,
          ),
        )
        .toList();
  }

  @override
  Future<CorePrompterSnapshot> loadScript(int scriptId) async {
    final s = _scripts[scriptId]!;
    _prompter = CorePrompterSnapshot(
      scriptId: s.id,
      title: s.title,
      isPlaying: _prompter.isPlaying,
      scrollOffset: 0,
      maxScrollExtent: _prompter.maxScrollExtent,
      scrollProgress: 0,
      scrollSpeed: _prompter.scrollSpeed,
      fontSize: _prompter.fontSize,
      sideMargin: _prompter.sideMargin,
      scrollMode: _prompter.scrollMode,
    );
    return _prompter;
  }

  @override
  Future<CorePrompterSnapshot> controlPrompter(String action) async {
    final playing = switch (action) {
      'play' => true,
      'pause' => false,
      'toggle' => !_prompter.isPlaying,
      _ => _prompter.isPlaying,
    };
    _prompter = CorePrompterSnapshot(
      scriptId: _prompter.scriptId,
      title: _prompter.title,
      isPlaying: playing,
      scrollOffset: _prompter.scrollOffset,
      maxScrollExtent: _prompter.maxScrollExtent,
      scrollProgress: _prompter.scrollProgress,
      scrollSpeed: _prompter.scrollSpeed,
      fontSize: _prompter.fontSize,
      sideMargin: _prompter.sideMargin,
      scrollMode: _prompter.scrollMode,
    );
    return _prompter;
  }

  @override
  Future<CorePrompterSnapshot> scrollPrompter(CoreScrollRequest request) async {
    var nextOffset = _prompter.scrollOffset;
    if (request.progress != null) {
      nextOffset =
          request.progress!.clamp(0.0, 1.0) * _prompter.maxScrollExtent;
    } else if (request.offset != null) {
      nextOffset = request.offset!.clamp(0.0, _prompter.maxScrollExtent);
    } else if (request.delta != null) {
      nextOffset = (_prompter.scrollOffset + request.delta!)
          .clamp(0.0, _prompter.maxScrollExtent);
    }
    _prompter = CorePrompterSnapshot(
      scriptId: _prompter.scriptId,
      title: _prompter.title,
      isPlaying: _prompter.isPlaying,
      scrollOffset: nextOffset,
      maxScrollExtent: _prompter.maxScrollExtent,
      scrollProgress: nextOffset / _prompter.maxScrollExtent,
      scrollSpeed: _prompter.scrollSpeed,
      fontSize: _prompter.fontSize,
      sideMargin: _prompter.sideMargin,
      scrollMode: _prompter.scrollMode,
    );
    return _prompter;
  }

  @override
  Future<CorePrompterSnapshot> updatePrompterSettings(
    CorePrompterSettingsPatch patch,
  ) async {
    _prompter = CorePrompterSnapshot(
      scriptId: _prompter.scriptId,
      title: _prompter.title,
      isPlaying: _prompter.isPlaying,
      scrollOffset: _prompter.scrollOffset,
      maxScrollExtent: _prompter.maxScrollExtent,
      scrollProgress: _prompter.scrollProgress,
      scrollSpeed: patch.scrollSpeed ?? _prompter.scrollSpeed,
      fontSize: patch.fontSize ?? _prompter.fontSize,
      sideMargin: patch.sideMargin ?? _prompter.sideMargin,
      scrollMode: patch.scrollMode ?? _prompter.scrollMode,
    );
    return _prompter;
  }

  @override
  Future<CoreScriptDetail> updateScript({
    required int scriptId,
    String? title,
    String? text,
  }) async {
    final prev = _scripts[scriptId]!;
    final updated = CoreScriptDetail(
      id: scriptId,
      title: title ?? prev.title,
      text: text ?? prev.text,
      createdAt: prev.createdAt,
    );
    _scripts[scriptId] = updated;
    return updated;
  }

  @override
  Future<CoreWindowSnapshot> setWindowMode(String mode) async {
    _window = CoreWindowSnapshot(
      supported: true,
      mode: mode,
      backgroundOpacity: _window.backgroundOpacity,
      alwaysOnTop: mode != 'normal',
      excludeFromCapture: _window.excludeFromCapture,
      clickThrough: _window.clickThrough,
    );
    return _window;
  }

  @override
  Future<CoreWindowSnapshot> updateWindowOptions(
    CoreWindowOptionsPatch patch,
  ) async {
    _window = CoreWindowSnapshot(
      supported: true,
      mode: _window.mode,
      backgroundOpacity: patch.backgroundOpacity ?? _window.backgroundOpacity,
      alwaysOnTop: patch.alwaysOnTop ?? _window.alwaysOnTop,
      excludeFromCapture: patch.excludeFromCapture ?? _window.excludeFromCapture,
      clickThrough: patch.clickThrough ?? _window.clickThrough,
      notchAlignment: patch.notchAlignment ?? _window.notchAlignment,
      visible: patch.visible ?? _window.visible,
    );
    return _window;
  }
}

void main() {
  test('AsrModelInfo uses valid GitHub proxy mirrors and legacy JSON compat',
      () {
    final desktopPro = kBuiltInAsrModels
        .firstWhere((m) => m.tier == AsrModelTier.desktopPro);
    expect(desktopPro.desktopRecommended, isTrue);
    expect(desktopPro.architecture, AsrModelArchitecture.paraformer);
    expect(desktopPro.downloadSources.length, 5);
    expect(
      desktopPro.downloadSources.any((s) => s.url.contains('hf-mirror.com')),
      isFalse,
    );
    expect(desktopPro.downloadSources.last.isOfficial, isTrue);

    final legacy = AsrModelInfo.fromJson({
      'id': 'legacy-1',
      'name': 'Legacy',
      'downloadUrl': 'https://example.com/model.tar.bz2',
      'description': 'Legacy entry',
    });
    expect(legacy.effectiveSources.length, 1);
    expect(legacy.downloadUrl, 'https://example.com/model.tar.bz2');
  });

  test('ModelDownloadService rejects Zip-Slip traversal and preserves existing dir',
      () async {
    final tmp = await Directory.systemTemp.createTemp('musecue_core_test_');
    try {
      final dest = Directory('${tmp.path}/model');
      await dest.create(recursive: true);
      await File('${dest.path}/keep.txt').writeAsString('safe');

      final archive = Archive()
        ..addFile(ArchiveFile('../escape.txt', 4, utf8.encode('evil')));
      final zipBytes = ZipEncoder().encode(archive);
      final zipFile = File('${tmp.path}/evil.zip');
      await zipFile.writeAsBytes(zipBytes);

      final svc = ModelDownloadService();
      await expectLater(
        () => svc.extractArchiveToDir(zipFile.path, dest.path, isTarBz2: false),
        throwsA(isA<FormatException>()),
      );

      // Existing model directory must remain intact after failed atomic extract.
      expect(await File('${dest.path}/keep.txt').readAsString(), 'safe');
      expect(await File('${tmp.path}/escape.txt').exists(), isFalse);
    } finally {
      await tmp.delete(recursive: true);
    }
  });

  test(
      'McpJsonRpcHandler handles initialize, templates, script CRUD, scroll, and window',
      () async {
    final facade = _FakeFacade();
    final invoked = <String>[];
    final handler = McpJsonRpcHandler(
      facade: facade,
      onToolInvoked: (name, args, ok, error) {
        if (ok) invoked.add(name);
      },
    );

    final init = await handler.handleRequest({
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'initialize',
    });
    expect(init?['result']['protocolVersion'], McpJsonRpcHandler.protocolVersion);

    final templates = await handler.handleRequest({
      'jsonrpc': '2.0',
      'id': 11,
      'method': 'resources/templates/list',
    });
    expect(
      templates?['result']['resourceTemplates'][0]['uriTemplate'],
      'musecue://scripts/{id}',
    );

    final notif = await handler.handleRequest({
      'jsonrpc': '2.0',
      'method': 'notifications/initialized',
    });
    expect(notif, isNull);

    final created = await handler.handleRequest({
      'jsonrpc': '2.0',
      'id': 2,
      'method': 'tools/call',
      'params': {
        'name': 'create_script',
        'arguments': {
          'title': '测试口播稿',
          'text': '大家好，欢迎来到 MuseCue。',
          'loadImmediately': true,
        },
      },
    });
    expect(created?['result']['isError'], isFalse);

    final scrolled = await handler.handleRequest({
      'jsonrpc': '2.0',
      'id': 3,
      'method': 'tools/call',
      'params': {
        'name': 'scroll_prompter',
        'arguments': {'progress': 0.5},
      },
    });
    final scrolledData = jsonDecode(
      scrolled?['result']['content'][0]['text'] as String,
    ) as Map<String, dynamic>;
    expect(scrolledData['scrollProgress'], closeTo(0.5, 0.001));
    expect(scrolledData['scrollOffset'], closeTo(500.0, 0.1));

    final updatedSettings = await handler.handleRequest({
      'jsonrpc': '2.0',
      'id': 4,
      'method': 'tools/call',
      'params': {
        'name': 'set_prompter_settings',
        'arguments': {'scrollSpeed': 2.5, 'fontSize': 48},
      },
    });
    final settingsData = jsonDecode(
      updatedSettings?['result']['content'][0]['text'] as String,
    ) as Map<String, dynamic>;
    expect(settingsData['scrollSpeed'], 2.5);
    expect(settingsData['fontSize'], 48.0);

    final win = await handler.handleRequest({
      'jsonrpc': '2.0',
      'id': 5,
      'method': 'tools/call',
      'params': {
        'name': 'set_window_mode',
        'arguments': {'mode': 'topDocked'},
      },
    });
    final winData = jsonDecode(
      win?['result']['content'][0]['text'] as String,
    ) as Map<String, dynamic>;
    expect(winData['mode'], 'topDocked');

    final stateRes = await handler.handleRequest({
      'jsonrpc': '2.0',
      'id': 6,
      'method': 'resources/read',
      'params': {'uri': 'musecue://prompter/state'},
    });
    expect(stateRes?['result']['contents'][0]['uri'], 'musecue://prompter/state');
    expect(invoked, [
      'create_script',
      'scroll_prompter',
      'set_prompter_settings',
      'set_window_mode',
    ]);
  });
}
