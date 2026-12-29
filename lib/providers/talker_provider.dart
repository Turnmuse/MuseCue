import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/core/app_diagnostics.dart';
import 'package:path_provider/path_provider.dart';
import 'package:talker_flutter/talker_flutter.dart';

const int _kMaxLogFileBytes = 2 * 1024 * 1024; // 2 MB

final talkerProvider = Provider<Talker>((ref) {
  throw UnimplementedError(
    'talkerProvider must be overridden in ProviderScope',
  );
});

Future<Talker> createTalker() async {
  final dir = await getApplicationDocumentsDirectory();
  final logFile = File('${dir.path}/musecue_logs.txt');
  final backupFile = File('${dir.path}/musecue_logs.prev.txt');

  // Rotate log file on startup when it grows beyond 2 MB.
  try {
    if (await logFile.exists() && await logFile.length() > _kMaxLogFileBytes) {
      if (await backupFile.exists()) {
        await backupFile.delete();
      }
      await logFile.rename(backupFile.path);
    }
  } catch (_) {}

  final talker = TalkerFlutter.init(
    settings: TalkerSettings(useHistory: true, maxHistoryItems: 1000),
    observer: _FileObserver(logFile),
  );

  AppDiagnostics.instance.attach(talker, logFilePath: logFile.path);
  talker.info(
    '[BOOT] os=${Platform.operatingSystem} version="${Platform.operatingSystemVersion}" logFile=${logFile.path}',
  );

  return talker;
}

class _FileObserver extends TalkerObserver {
  _FileObserver(this._file);

  final File _file;

  @override
  void onError(TalkerError err) => _write(err.generateTextMessage());

  @override
  void onException(TalkerException err) => _write(err.generateTextMessage());

  @override
  void onLog(TalkerData log) => _write(log.generateTextMessage());

  void _write(String message) {
    try {
      _file.writeAsStringSync('$message\n', mode: FileMode.append);
    } catch (_) {}
  }
}
