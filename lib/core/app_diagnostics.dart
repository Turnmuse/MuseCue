import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:talker/talker.dart';

/// Centralized diagnostic trail capturing current route, recent user actions,
/// and crash context so every error in `musecue_logs.txt` clearly identifies
/// which page and which action triggered it.
class AppDiagnostics {
  AppDiagnostics._();

  static final AppDiagnostics instance = AppDiagnostics._();
  static const int _maxBreadcrumbs = 20;

  Talker? _talker;
  String? _logFilePath;
  String _currentRoute = '/';
  final ListQueue<String> _breadcrumbs = ListQueue<String>();

  String get currentRoute => _currentRoute;
  String? get logFilePath => _logFilePath;
  List<String> get recentBreadcrumbs => List.unmodifiable(_breadcrumbs);

  void attach(Talker talker, {String? logFilePath}) {
    _talker = talker;
    _logFilePath = logFilePath;
  }

  void recordRoute(String event, String route) {
    final normalized = route.isEmpty ? 'unnamed' : route;
    if (event == 'push' || event == 'replace' || event == 'pop_to') {
      _currentRoute = normalized;
    }
    final line = '[NAV:$event] $normalized';
    _pushBreadcrumb(line);
    _talker?.info(line);
  }

  void recordAction(
    String scope,
    String action, [
    Map<String, Object?>? details,
  ]) {
    final suffix = (details == null || details.isEmpty)
        ? ''
        : ' ${details.entries.map((e) => '${e.key}=${e.value}').join(', ')}';
    final line = '[ACT:$scope] $action$suffix (page=$_currentRoute)';
    _pushBreadcrumb(line);
    _talker?.info(line);
  }

  void recordWarning(String scope, String message) {
    final line = '[WARN:$scope] $message (page=$_currentRoute)';
    _pushBreadcrumb(line);
    _talker?.warning(line);
  }

  String formatCrashContext() {
    final os = kIsWeb ? 'web' : '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    final recent = _breadcrumbs.toList().reversed.take(8).toList().reversed;
    final buf = StringBuffer()
      ..writeln('CurrentPage: $_currentRoute')
      ..writeln('Platform: $os');
    if (recent.isNotEmpty) {
      buf.writeln('RecentBreadcrumbs:');
      for (final b in recent) {
        buf.writeln('  $b');
      }
    }
    return buf.toString().trimRight();
  }

  void _pushBreadcrumb(String entry) {
    final now = DateTime.now();
    final ts =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    if (_breadcrumbs.length >= _maxBreadcrumbs) {
      _breadcrumbs.removeFirst();
    }
    _breadcrumbs.add('[$ts] $entry');
  }
}

/// Automatically logs every GoRouter / Navigator page transition.
class MuseCueRouteObserver extends NavigatorObserver {
  String _nameOf(Route<dynamic>? route) {
    if (route == null) return 'none';
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) return name;
    return route.runtimeType.toString();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    AppDiagnostics.instance.recordRoute('push', _nameOf(route));
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    AppDiagnostics.instance.recordRoute('pop_to', _nameOf(previousRoute));
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    AppDiagnostics.instance.recordRoute('replace', _nameOf(newRoute));
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    AppDiagnostics.instance.recordRoute('remove', _nameOf(route));
  }
}
