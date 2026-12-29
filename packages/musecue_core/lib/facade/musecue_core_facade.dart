class CoreScriptSummary {
  final int id;
  final String title;
  final String preview;
  final DateTime createdAt;

  const CoreScriptSummary({
    required this.id,
    required this.title,
    required this.preview,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'preview': preview,
        'createdAt': createdAt.toIso8601String(),
      };
}

class CoreScriptDetail {
  final int id;
  final String title;
  final String text;
  final double? scrollPosition;
  final DateTime createdAt;

  const CoreScriptDetail({
    required this.id,
    required this.title,
    required this.text,
    this.scrollPosition,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'text': text,
        'scrollPosition': scrollPosition,
        'createdAt': createdAt.toIso8601String(),
      };
}

class CorePrompterSnapshot {
  final int? scriptId;
  final String? title;
  final bool isPlaying;
  final double scrollOffset;
  final double maxScrollExtent;
  final double scrollProgress;
  final double scrollSpeed;
  final double fontSize;
  final double sideMargin;
  final String scrollMode;
  final String? currentChapter;

  const CorePrompterSnapshot({
    this.scriptId,
    this.title,
    required this.isPlaying,
    required this.scrollOffset,
    required this.maxScrollExtent,
    required this.scrollProgress,
    required this.scrollSpeed,
    required this.fontSize,
    required this.sideMargin,
    required this.scrollMode,
    this.currentChapter,
  });

  Map<String, dynamic> toJson() => {
        'scriptId': scriptId,
        'title': title,
        'isPlaying': isPlaying,
        'scrollOffset': scrollOffset,
        'maxScrollExtent': maxScrollExtent,
        'scrollProgress': scrollProgress,
        'scrollSpeed': scrollSpeed,
        'fontSize': fontSize,
        'sideMargin': sideMargin,
        'scrollMode': scrollMode,
        'currentChapter': currentChapter,
      };
}

class CoreWindowSnapshot {
  final bool supported;
  final String mode;
  final double backgroundOpacity;
  final bool alwaysOnTop;
  final bool excludeFromCapture;
  final bool clickThrough;
  final String? notchAlignment;
  final bool visible;

  const CoreWindowSnapshot({
    required this.supported,
    required this.mode,
    this.backgroundOpacity = 1.0,
    this.alwaysOnTop = false,
    this.excludeFromCapture = false,
    this.clickThrough = false,
    this.notchAlignment,
    this.visible = true,
  });

  Map<String, dynamic> toJson() => {
        'supported': supported,
        'mode': mode,
        'backgroundOpacity': backgroundOpacity,
        'alwaysOnTop': alwaysOnTop,
        'excludeFromCapture': excludeFromCapture,
        'clickThrough': clickThrough,
        if (notchAlignment != null) 'notchAlignment': notchAlignment,
        'visible': visible,
      };
}

class CoreScrollRequest {
  /// Normalized scroll progress [0.0..1.0].
  final double? progress;

  /// Absolute scroll offset in logical pixels.
  final double? offset;

  /// Relative scroll delta in logical pixels (positive = down, negative = up).
  final double? delta;

  const CoreScrollRequest({
    this.progress,
    this.offset,
    this.delta,
  });
}

class CorePrompterSettingsPatch {
  final double? scrollSpeed;
  final double? fontSize;
  final double? sideMargin;
  final String? scrollMode;
  final bool? lineHeightEnabled;
  final double? lineHeight;
  final bool? mirroredX;
  final bool? mirroredY;
  final bool? showCurrentChapter;

  const CorePrompterSettingsPatch({
    this.scrollSpeed,
    this.fontSize,
    this.sideMargin,
    this.scrollMode,
    this.lineHeightEnabled,
    this.lineHeight,
    this.mirroredX,
    this.mirroredY,
    this.showCurrentChapter,
  });
}

class CoreWindowOptionsPatch {
  final double? backgroundOpacity;
  final bool? alwaysOnTop;
  final bool? excludeFromCapture;
  final bool? clickThrough;
  final String? notchAlignment;
  final bool? visible;

  const CoreWindowOptionsPatch({
    this.backgroundOpacity,
    this.alwaysOnTop,
    this.excludeFromCapture,
    this.clickThrough,
    this.notchAlignment,
    this.visible,
  });
}

/// Unified headless business facade shared by Mobile UI, Desktop UI,
/// Web Remote (Director Mode), and local MCP Server.
abstract class MuseCueCoreFacade {
  Future<List<CoreScriptSummary>> listScripts({String? query});
  Future<CoreScriptDetail> getScript(int scriptId);
  Future<CoreScriptDetail> createScript({
    required String title,
    required String text,
    bool loadImmediately = false,
  });
  Future<CoreScriptDetail> updateScript({
    required int scriptId,
    String? title,
    String? text,
  });
  Future<void> deleteScript(int scriptId);
  Future<CorePrompterSnapshot> loadScript(int scriptId);

  Future<CorePrompterSnapshot> controlPrompter(String action);
  Future<CorePrompterSnapshot> scrollPrompter(CoreScrollRequest request);
  Future<CorePrompterSnapshot> updatePrompterSettings(
    CorePrompterSettingsPatch patch,
  );
  CorePrompterSnapshot getPrompterSnapshot();

  CoreWindowSnapshot getWindowSnapshot();
  Future<CoreWindowSnapshot> setWindowMode(String mode);
  Future<CoreWindowSnapshot> updateWindowOptions(
    CoreWindowOptionsPatch patch,
  );
}
