import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/core/app_diagnostics.dart';
import 'package:talker/talker.dart';

void registerCrashHandlers(Talker talker) {
  FlutterError.onError = (FlutterErrorDetails details) {
    final contextDesc = details.context?.toDescription();
    final msg = StringBuffer('Flutter framework error')
      ..writeln()
      ..writeln(AppDiagnostics.instance.formatCrashContext());
    if (contextDesc != null && contextDesc.isNotEmpty) {
      msg
        ..writeln()
        ..write('Context: $contextDesc');
    }
    talker.handle(details.exception, details.stack, msg.toString());
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    final msg =
        'Uncaught platform error\n${AppDiagnostics.instance.formatCrashContext()}';
    talker.handle(error, stack, msg);
    return true;
  };
}
