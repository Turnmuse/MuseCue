import 'dart:convert';

enum DesktopWindowMode {
  normal,
  floating,
  topDocked,
}

enum NotchAlignment {
  belowNotch,
  aroundNotch,
}

class DesktopDisplayInfo {
  final String id;
  final bool isPrimary;
  final double x;
  final double y;
  final double width;
  final double height;
  final double visibleX;
  final double visibleY;
  final double visibleWidth;
  final double visibleHeight;
  final bool hasNotch;
  final double safeTopInset;

  const DesktopDisplayInfo({
    required this.id,
    required this.isPrimary,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.visibleX,
    required this.visibleY,
    required this.visibleWidth,
    required this.visibleHeight,
    this.hasNotch = false,
    this.safeTopInset = 0,
  });

  factory DesktopDisplayInfo.fromMap(Map<dynamic, dynamic> map) {
    return DesktopDisplayInfo(
      id: map['id']?.toString() ?? 'primary',
      isPrimary: map['isPrimary'] == true,
      x: (map['x'] as num?)?.toDouble() ?? 0,
      y: (map['y'] as num?)?.toDouble() ?? 0,
      width: (map['width'] as num?)?.toDouble() ?? 1280,
      height: (map['height'] as num?)?.toDouble() ?? 800,
      visibleX: (map['visibleX'] as num?)?.toDouble() ?? 0,
      visibleY: (map['visibleY'] as num?)?.toDouble() ?? 0,
      visibleWidth: (map['visibleWidth'] as num?)?.toDouble() ?? 1280,
      visibleHeight: (map['visibleHeight'] as num?)?.toDouble() ?? 800,
      hasNotch: map['hasNotch'] == true,
      safeTopInset: (map['safeTopInset'] as num?)?.toDouble() ?? 0,
    );
  }
}

class DesktopWindowProfile {
  final double? x;
  final double? y;
  final double width;
  final double height;
  final String displayId;
  final double horizontalOffset;
  final NotchAlignment notchAlignment;
  final double backgroundOpacity;
  final bool alwaysOnTop;
  final bool excludeFromCapture;
  final bool clickThrough;
  final bool autoHideChrome;

  // Per-mode independent reading & scrolling overrides (PC-only).
  final double? fontSize;
  final double? sideMargin;
  final double? lineHeight;
  final bool? lineHeightEnabled;
  final double? scrollSpeed;

  const DesktopWindowProfile({
    this.x,
    this.y,
    required this.width,
    required this.height,
    this.displayId = 'primary',
    this.horizontalOffset = 0,
    this.notchAlignment = NotchAlignment.aroundNotch,
    this.backgroundOpacity = 1.0,
    this.alwaysOnTop = false,
    this.excludeFromCapture = false,
    this.clickThrough = false,
    this.autoHideChrome = false,
    this.fontSize,
    this.sideMargin,
    this.lineHeight,
    this.lineHeightEnabled,
    this.scrollSpeed,
  });

  factory DesktopWindowProfile.defaultsFor(DesktopWindowMode mode) {
    return switch (mode) {
      DesktopWindowMode.normal => const DesktopWindowProfile(
          width: 1120,
          height: 760,
          backgroundOpacity: 1.0,
          alwaysOnTop: false,
          excludeFromCapture: false,
          clickThrough: false,
          autoHideChrome: false,
        ),
      DesktopWindowMode.floating => const DesktopWindowProfile(
          width: 640,
          height: 280,
          backgroundOpacity: 0.78,
          alwaysOnTop: true,
          excludeFromCapture: true,
          clickThrough: false,
          autoHideChrome: true,
          fontSize: 28.0,
          sideMargin: 6.0,
          lineHeight: 1.3,
          lineHeightEnabled: true,
          scrollSpeed: 1.0,
        ),
      DesktopWindowMode.topDocked => const DesktopWindowProfile(
          width: 720,
          height: 220,
          horizontalOffset: 0,
          notchAlignment: NotchAlignment.aroundNotch,
          backgroundOpacity: 0.84,
          alwaysOnTop: true,
          excludeFromCapture: true,
          clickThrough: false,
          autoHideChrome: true,
          fontSize: 22.0,
          sideMargin: 4.0,
          lineHeight: 1.25,
          lineHeightEnabled: true,
          scrollSpeed: 0.9,
        ),
    };
  }

  DesktopWindowProfile copyWith({
    double? x,
    double? y,
    double? width,
    double? height,
    String? displayId,
    double? horizontalOffset,
    NotchAlignment? notchAlignment,
    double? backgroundOpacity,
    bool? alwaysOnTop,
    bool? excludeFromCapture,
    bool? clickThrough,
    bool? autoHideChrome,
    double? fontSize,
    double? sideMargin,
    double? lineHeight,
    bool? lineHeightEnabled,
    double? scrollSpeed,
  }) {
    return DesktopWindowProfile(
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      displayId: displayId ?? this.displayId,
      horizontalOffset: horizontalOffset ?? this.horizontalOffset,
      notchAlignment: notchAlignment ?? this.notchAlignment,
      backgroundOpacity:
          (backgroundOpacity ?? this.backgroundOpacity).clamp(0.15, 1.0),
      alwaysOnTop: alwaysOnTop ?? this.alwaysOnTop,
      excludeFromCapture: excludeFromCapture ?? this.excludeFromCapture,
      clickThrough: clickThrough ?? this.clickThrough,
      autoHideChrome: autoHideChrome ?? this.autoHideChrome,
      fontSize: fontSize ?? this.fontSize,
      sideMargin: sideMargin ?? this.sideMargin,
      lineHeight: lineHeight ?? this.lineHeight,
      lineHeightEnabled: lineHeightEnabled ?? this.lineHeightEnabled,
      scrollSpeed: scrollSpeed ?? this.scrollSpeed,
    );
  }

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'displayId': displayId,
        'horizontalOffset': horizontalOffset,
        'notchAlignment': notchAlignment.name,
        'backgroundOpacity': backgroundOpacity,
        'alwaysOnTop': alwaysOnTop,
        'excludeFromCapture': excludeFromCapture,
        'clickThrough': clickThrough,
        'autoHideChrome': autoHideChrome,
        'fontSize': fontSize,
        'sideMargin': sideMargin,
        'lineHeight': lineHeight,
        'lineHeightEnabled': lineHeightEnabled,
        'scrollSpeed': scrollSpeed,
      };

  factory DesktopWindowProfile.fromJson(
    Map<String, dynamic> json,
    DesktopWindowMode fallbackMode,
  ) {
    final def = DesktopWindowProfile.defaultsFor(fallbackMode);
    return DesktopWindowProfile(
      x: (json['x'] as num?)?.toDouble(),
      y: (json['y'] as num?)?.toDouble(),
      width: (json['width'] as num?)?.toDouble() ?? def.width,
      height: (json['height'] as num?)?.toDouble() ?? def.height,
      displayId: json['displayId'] as String? ?? def.displayId,
      horizontalOffset:
          (json['horizontalOffset'] as num?)?.toDouble() ?? def.horizontalOffset,
      notchAlignment: NotchAlignment.values.firstWhere(
        (n) => n.name == json['notchAlignment'],
        orElse: () => def.notchAlignment,
      ),
      backgroundOpacity: ((json['backgroundOpacity'] as num?)?.toDouble() ??
              def.backgroundOpacity)
          .clamp(0.15, 1.0),
      alwaysOnTop: json['alwaysOnTop'] as bool? ?? def.alwaysOnTop,
      excludeFromCapture:
          json['excludeFromCapture'] as bool? ?? def.excludeFromCapture,
      clickThrough: json['clickThrough'] as bool? ?? def.clickThrough,
      autoHideChrome: json['autoHideChrome'] as bool? ?? def.autoHideChrome,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? def.fontSize,
      sideMargin: (json['sideMargin'] as num?)?.toDouble() ?? def.sideMargin,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? def.lineHeight,
      lineHeightEnabled:
          json['lineHeightEnabled'] as bool? ?? def.lineHeightEnabled,
      scrollSpeed: (json['scrollSpeed'] as num?)?.toDouble() ?? def.scrollSpeed,
    );
  }
}

class DesktopWindowPreferences {
  final int schemaVersion;
  final DesktopWindowMode lastMode;
  final bool globalHotkeysEnabled;
  final DesktopWindowProfile normal;
  final DesktopWindowProfile floating;
  final DesktopWindowProfile topDocked;

  const DesktopWindowPreferences({
    this.schemaVersion = 2,
    this.lastMode = DesktopWindowMode.normal,
    this.globalHotkeysEnabled = true,
    required this.normal,
    required this.floating,
    required this.topDocked,
  });

  factory DesktopWindowPreferences.defaults() => DesktopWindowPreferences(
        normal: DesktopWindowProfile.defaultsFor(DesktopWindowMode.normal),
        floating: DesktopWindowProfile.defaultsFor(DesktopWindowMode.floating),
        topDocked: DesktopWindowProfile.defaultsFor(DesktopWindowMode.topDocked),
      );

  DesktopWindowProfile profileFor(DesktopWindowMode mode) => switch (mode) {
        DesktopWindowMode.normal => normal,
        DesktopWindowMode.floating => floating,
        DesktopWindowMode.topDocked => topDocked,
      };

  DesktopWindowPreferences copyWithModeProfile(
    DesktopWindowMode mode,
    DesktopWindowProfile profile,
  ) =>
      switch (mode) {
        DesktopWindowMode.normal => copyWith(normal: profile),
        DesktopWindowMode.floating => copyWith(floating: profile),
        DesktopWindowMode.topDocked => copyWith(topDocked: profile),
      };

  DesktopWindowPreferences copyWith({
    DesktopWindowMode? lastMode,
    bool? globalHotkeysEnabled,
    DesktopWindowProfile? normal,
    DesktopWindowProfile? floating,
    DesktopWindowProfile? topDocked,
  }) {
    return DesktopWindowPreferences(
      schemaVersion: schemaVersion,
      lastMode: lastMode ?? this.lastMode,
      globalHotkeysEnabled: globalHotkeysEnabled ?? this.globalHotkeysEnabled,
      normal: normal ?? this.normal,
      floating: floating ?? this.floating,
      topDocked: topDocked ?? this.topDocked,
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'lastMode': lastMode.name,
        'globalHotkeysEnabled': globalHotkeysEnabled,
        'profiles': {
          'normal': normal.toJson(),
          'floating': floating.toJson(),
          'topDocked': topDocked.toJson(),
        },
      };

  String encode() => jsonEncode(toJson());

  factory DesktopWindowPreferences.decode(String? raw) {
    if (raw == null || raw.isEmpty) return DesktopWindowPreferences.defaults();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final profiles = map['profiles'] as Map<String, dynamic>? ?? const {};
      return DesktopWindowPreferences(
        schemaVersion: map['schemaVersion'] as int? ?? 2,
        lastMode: DesktopWindowMode.values.firstWhere(
          (m) => m.name == map['lastMode'],
          orElse: () => DesktopWindowMode.normal,
        ),
        globalHotkeysEnabled: map['globalHotkeysEnabled'] as bool? ?? true,
        normal: profiles['normal'] is Map<String, dynamic>
            ? DesktopWindowProfile.fromJson(
                profiles['normal'] as Map<String, dynamic>,
                DesktopWindowMode.normal,
              )
            : DesktopWindowProfile.defaultsFor(DesktopWindowMode.normal),
        floating: profiles['floating'] is Map<String, dynamic>
            ? DesktopWindowProfile.fromJson(
                profiles['floating'] as Map<String, dynamic>,
                DesktopWindowMode.floating,
              )
            : DesktopWindowProfile.defaultsFor(DesktopWindowMode.floating),
        topDocked: profiles['topDocked'] is Map<String, dynamic>
            ? DesktopWindowProfile.fromJson(
                profiles['topDocked'] as Map<String, dynamic>,
                DesktopWindowMode.topDocked,
              )
            : DesktopWindowProfile.defaultsFor(DesktopWindowMode.topDocked),
      );
    } catch (_) {
      return DesktopWindowPreferences.defaults();
    }
  }
}

/// Validates saved window bounds against active displays to guarantee the
/// window can never become stranded off-screen after unplugging a monitor.
({double x, double y, double width, double height}) ensureVisibleBounds({
  required DesktopWindowProfile profile,
  required List<DesktopDisplayInfo> displays,
}) {
  final primary = displays.isNotEmpty
      ? displays.firstWhere((d) => d.isPrimary, orElse: () => displays.first)
      : const DesktopDisplayInfo(
          id: 'primary',
          isPrimary: true,
          x: 0,
          y: 0,
          width: 1440,
          height: 900,
          visibleX: 0,
          visibleY: 0,
          visibleWidth: 1440,
          visibleHeight: 900,
        );

  final w = profile.width.clamp(320.0, primary.visibleWidth);
  final h = profile.height.clamp(110.0, primary.visibleHeight);

  if (profile.x == null || profile.y == null || displays.isEmpty) {
    return (
      x: primary.visibleX + (primary.visibleWidth - w) / 2,
      y: primary.visibleY + (primary.visibleHeight - h) / 2,
      width: w,
      height: h,
    );
  }

  final left = profile.x!;
  final top = profile.y!;
  final right = left + w;
  final bottom = top + h;
  final area = w * h;

  for (final d in displays) {
    final ix1 = left > d.visibleX ? left : d.visibleX;
    final iy1 = top > d.visibleY ? top : d.visibleY;
    final ix2 = right < d.visibleX + d.visibleWidth
        ? right
        : d.visibleX + d.visibleWidth;
    final iy2 = bottom < d.visibleY + d.visibleHeight
        ? bottom
        : d.visibleY + d.visibleHeight;
    if (ix2 > ix1 && iy2 > iy1) {
      final interArea = (ix2 - ix1) * (iy2 - iy1);
      if (area > 0 && interArea / area >= 0.3) {
        return (x: left, y: top, width: w, height: h);
      }
    }
  }

  return (
    x: primary.visibleX + (primary.visibleWidth - w) / 2,
    y: primary.visibleY + (primary.visibleHeight - h) / 2,
    width: w,
    height: h,
  );
}
