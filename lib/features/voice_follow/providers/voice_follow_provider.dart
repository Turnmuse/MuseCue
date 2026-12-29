import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/core/app_diagnostics.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:musecue/features/voice_follow/engine/sherpa_onnx_engine.dart';
import 'package:musecue/features/voice_follow/engine/speech_recognizer_engine.dart';
import 'package:musecue/features/voice_follow/matching/script_matcher.dart';
import 'package:musecue/features/voice_follow/matching/script_segmenter.dart';
import 'package:musecue/features/voice_follow/matching/voice_command_detector.dart';
import 'package:musecue/features/voice_follow/models/asr_model_info.dart';
import 'package:musecue/features/voice_follow/models/scroll_mode.dart';
import 'package:musecue/features/voice_follow/services/device_profiler.dart';
import 'package:musecue/features/voice_follow/services/model_manager_service.dart';
import 'package:musecue/providers/settings_provider.dart';

const _kScrollModePrefKey = 'prompter_scroll_mode';
const _kVoiceCmdEnabledKey = 'voice_cmd_enabled';
const _kVoiceCmdCustomUpKey = 'voice_cmd_custom_up_keywords';
const _kVoiceCmdCustomDownKey = 'voice_cmd_custom_down_keywords';
const _kVoiceCmdHiddenDefaultsKey = 'voice_cmd_hidden_defaults';

/// Persisted voice-scroll command configuration:
/// - Built-in defaults automatically adapt to the active app language, each
///   with a locked core up/down keyword that cannot be deleted.
/// - Custom user keywords are language-independent and always kept & active.
class VoiceCommandConfigNotifier extends Notifier<VoiceCommandConfig> {
  @override
  VoiceCommandConfig build() {
    _loadInitial();
    return VoiceCommandConfig(
      languageCode: PlatformDispatcher.instance.locale.languageCode,
    );
  }

  Future<void> _loadInitial() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_kVoiceCmdEnabledKey) ?? true;
    final customUp = prefs.getStringList(_kVoiceCmdCustomUpKey) ?? const [];
    final customDown = prefs.getStringList(_kVoiceCmdCustomDownKey) ?? const [];
    final hidden =
        prefs.getStringList(_kVoiceCmdHiddenDefaultsKey) ?? const [];
    state = state.copyWith(
      enabled: enabled,
      customUpKeywords: customUp,
      customDownKeywords: customDown,
      hiddenOptionalDefaults: hidden,
    );
  }

  Future<void> _persist(VoiceCommandConfig next) async {
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kVoiceCmdEnabledKey, next.enabled);
    await prefs.setStringList(_kVoiceCmdCustomUpKey, next.customUpKeywords);
    await prefs.setStringList(_kVoiceCmdCustomDownKey, next.customDownKeywords);
    await prefs.setStringList(
      _kVoiceCmdHiddenDefaultsKey,
      next.hiddenOptionalDefaults,
    );
  }

  void setLanguageCode(String languageCode) {
    final norm = languageCode.toLowerCase().split(RegExp(r'[-_@]')).first;
    if (norm.isEmpty || norm == state.languageCode) return;
    state = state.copyWith(languageCode: norm);
  }

  Future<void> setEnabled(bool enabled) async {
    await _persist(state.copyWith(enabled: enabled));
  }

  Future<void> addUpKeyword(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    // If re-adding a previously hidden optional default, unhide it.
    final hiddenKey = VoiceCommandConfig.hiddenKeyFor(
      state.languageCode,
      true,
      trimmed,
    );
    if (state.hiddenOptionalDefaults.contains(hiddenKey)) {
      await _persist(
        state.copyWith(
          hiddenOptionalDefaults: state.hiddenOptionalDefaults
              .where((k) => k != hiddenKey)
              .toList(),
        ),
      );
      return;
    }
    if (state.effectiveUpKeywords.any(
      (k) => k.toLowerCase() == trimmed.toLowerCase(),
    )) {
      return;
    }
    await _persist(
      state.copyWith(customUpKeywords: [...state.customUpKeywords, trimmed]),
    );
  }

  Future<void> removeUpKeyword(String keyword) async {
    if (state.isLockedUp(keyword)) return;
    if (state.isCustomUp(keyword)) {
      await _persist(
        state.copyWith(
          customUpKeywords: state.customUpKeywords
              .where((k) => k.toLowerCase() != keyword.toLowerCase())
              .toList(),
        ),
      );
      return;
    }
    final hiddenKey = VoiceCommandConfig.hiddenKeyFor(
      state.languageCode,
      true,
      keyword,
    );
    if (!state.hiddenOptionalDefaults.contains(hiddenKey)) {
      await _persist(
        state.copyWith(
          hiddenOptionalDefaults: [...state.hiddenOptionalDefaults, hiddenKey],
        ),
      );
    }
  }

  Future<void> addDownKeyword(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    final hiddenKey = VoiceCommandConfig.hiddenKeyFor(
      state.languageCode,
      false,
      trimmed,
    );
    if (state.hiddenOptionalDefaults.contains(hiddenKey)) {
      await _persist(
        state.copyWith(
          hiddenOptionalDefaults: state.hiddenOptionalDefaults
              .where((k) => k != hiddenKey)
              .toList(),
        ),
      );
      return;
    }
    if (state.effectiveDownKeywords.any(
      (k) => k.toLowerCase() == trimmed.toLowerCase(),
    )) {
      return;
    }
    await _persist(
      state.copyWith(
        customDownKeywords: [...state.customDownKeywords, trimmed],
      ),
    );
  }

  Future<void> removeDownKeyword(String keyword) async {
    if (state.isLockedDown(keyword)) return;
    if (state.isCustomDown(keyword)) {
      await _persist(
        state.copyWith(
          customDownKeywords: state.customDownKeywords
              .where((k) => k.toLowerCase() != keyword.toLowerCase())
              .toList(),
        ),
      );
      return;
    }
    final hiddenKey = VoiceCommandConfig.hiddenKeyFor(
      state.languageCode,
      false,
      keyword,
    );
    if (!state.hiddenOptionalDefaults.contains(hiddenKey)) {
      await _persist(
        state.copyWith(
          hiddenOptionalDefaults: [...state.hiddenOptionalDefaults, hiddenKey],
        ),
      );
    }
  }

  Future<void> resetDefaults() async {
    await _persist(
      VoiceCommandConfig(
        enabled: true,
        languageCode: state.languageCode,
        customUpKeywords: const [],
        customDownKeywords: const [],
        hiddenOptionalDefaults: const [],
      ),
    );
  }
}

final voiceCommandConfigProvider =
    NotifierProvider<VoiceCommandConfigNotifier, VoiceCommandConfig>(
      VoiceCommandConfigNotifier.new,
    );

/// Persisted scroll mode across the 3 coexisting modes:
/// 1. autoScroll (classic constant speed)
/// 2. voiceVolume (classic dB activation)
/// 3. voiceFollow (new offline speech-to-text script following)
class ScrollModeNotifier extends Notifier<PrompterScrollMode> {
  @override
  PrompterScrollMode build() {
    _loadInitial();
    return PrompterScrollMode.autoScroll;
  }

  Future<void> _loadInitial() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kScrollModePrefKey);
    if (saved != null) {
      state = PrompterScrollModeX.fromStorageKey(saved);
    } else {
      // Migrate from legacy voiceActivationEnabled boolean on first run.
      final settings = ref.read(settingsProvider).asData?.value;
      if (settings?.config.voiceActivationEnabled == true) {
        state = PrompterScrollMode.voiceVolume;
      }
    }
  }

  Future<void> setMode(PrompterScrollMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kScrollModePrefKey, mode.storageKey);

    // Keep legacy voiceActivationEnabled in sync so voiceVolume works seamlessly
    // and releases the microphone when switching to autoScroll or voiceFollow.
    final shouldEnableLegacyVoiceVolume =
        mode == PrompterScrollMode.voiceVolume;
    await ref
        .read(settingsProvider.notifier)
        .setVoiceActivationEnabled(shouldEnableLegacyVoiceVolume);
  }
}

final scrollModeProvider =
    NotifierProvider<ScrollModeNotifier, PrompterScrollMode>(
      ScrollModeNotifier.new,
      dependencies: [settingsProvider],
    );

/// State of the offline ASR Model Manager.
class ModelManagerState {
  final bool isLoading;
  final DevicePerformanceProfile? deviceProfile;
  final List<AsrModelInfo> allModels;
  final Set<String> installedIds;
  final String? selectedModelId;
  final String? activeDownloadModelId;
  final double downloadProgress;
  final String statusMessage;
  final String? errorMessage;
  final Map<String, int> remoteSizeBytes;

  const ModelManagerState({
    this.isLoading = true,
    this.deviceProfile,
    this.allModels = const [],
    this.installedIds = const {},
    this.selectedModelId,
    this.activeDownloadModelId,
    this.downloadProgress = 0.0,
    this.statusMessage = '',
    this.errorMessage,
    this.remoteSizeBytes = const {},
  });

  int displaySizeMB(AsrModelInfo model) {
    final probed = remoteSizeBytes[model.id];
    if (probed != null && probed > 0) {
      return (probed / (1024 * 1024)).round();
    }
    return model.approxSizeMB;
  }

  AsrModelInfo? get activeDownloadModel {
    final id = activeDownloadModelId;
    if (id == null) return null;
    for (final m in allModels) {
      if (m.id == id) return m;
    }
    return null;
  }

  AsrModelInfo? get selectedModel {
    if (selectedModelId == null) return null;
    for (final m in allModels) {
      if (m.id == selectedModelId && installedIds.contains(m.id)) {
        return m;
      }
    }
    return null;
  }

  ModelManagerState copyWith({
    bool? isLoading,
    DevicePerformanceProfile? deviceProfile,
    List<AsrModelInfo>? allModels,
    Set<String>? installedIds,
    String? selectedModelId,
    bool clearSelectedModel = false,
    String? activeDownloadModelId,
    bool clearActiveDownload = false,
    double? downloadProgress,
    String? statusMessage,
    String? errorMessage,
    bool clearError = false,
    Map<String, int>? remoteSizeBytes,
  }) {
    return ModelManagerState(
      isLoading: isLoading ?? this.isLoading,
      deviceProfile: deviceProfile ?? this.deviceProfile,
      allModels: allModels ?? this.allModels,
      installedIds: installedIds ?? this.installedIds,
      selectedModelId: clearSelectedModel
          ? null
          : (selectedModelId ?? this.selectedModelId),
      activeDownloadModelId: clearActiveDownload
          ? null
          : (activeDownloadModelId ?? this.activeDownloadModelId),
      downloadProgress: downloadProgress ?? this.downloadProgress,
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      remoteSizeBytes: remoteSizeBytes ?? this.remoteSizeBytes,
    );
  }
}

class ModelManagerNotifier extends Notifier<ModelManagerState> {
  final _service = ModelManagerService();
  final Set<String> _probedModelIds = {};

  @override
  ModelManagerState build() {
    Future.microtask(refresh);
    return ModelManagerState(allModels: kBuiltInAsrModels);
  }

  Future<void> refresh() async {
    final profile = await DeviceProfiler.profile();
    final custom = await _service.loadCustomModels();
    final all = [...kBuiltInAsrModels, ...custom];
    final installed = await _service.getInstalledModelIds(all);
    var selected = await _service.getSelectedModelId();

    // Auto-select an installed model if none selected yet.
    if (selected == null || !installed.contains(selected)) {
      selected = installed.contains(profile.recommendedModelId)
          ? profile.recommendedModelId
          : (installed.isNotEmpty ? installed.first : null);
      if (selected != null) {
        await _service.setSelectedModelId(selected);
      }
    }

    // Preserve active download progress/status across page switches & refreshes.
    state = state.copyWith(
      isLoading: false,
      deviceProfile: profile,
      allModels: all,
      installedIds: installed,
      selectedModelId: selected,
      clearSelectedModel: selected == null,
      clearError: state.activeDownloadModelId == null,
    );

    unawaited(_probeMissingRemoteSizes(all));
  }

  Future<void> _probeMissingRemoteSizes(List<AsrModelInfo> models) async {
    for (final m in models) {
      if (m.isCustomImported || _probedModelIds.contains(m.id)) continue;
      _probedModelIds.add(m.id);
      final bytes = await _service.probeRemoteSizeBytes(m);
      if (bytes != null && bytes > 0) {
        state = state.copyWith(
          remoteSizeBytes: {...state.remoteSizeBytes, m.id: bytes},
        );
      }
    }
  }

  void startDownloadInBackground(AsrModelInfo model) {
    unawaited(downloadModel(model));
  }

  Future<void> selectModel(String modelId) async {
    if (!state.installedIds.contains(modelId)) return;
    await _service.setSelectedModelId(modelId);
    state = state.copyWith(selectedModelId: modelId, clearError: true);
  }

  Future<void> downloadModel(AsrModelInfo model) async {
    if (state.activeDownloadModelId != null) return;
    AppDiagnostics.instance.recordAction(
      'model',
      'download_start',
      {'id': model.id, 'sizeMB': state.displaySizeMB(model)},
    );
    state = state.copyWith(
      activeDownloadModelId: model.id,
      downloadProgress: 0.0,
      statusMessage: '准备下载...',
      clearError: true,
    );

    try {
      await _service.downloadAndInstallModel(
        model,
        onProgress: (p, msg) {
          state = state.copyWith(downloadProgress: p, statusMessage: msg);
        },
      );
      await _service.setSelectedModelId(model.id);
      await refresh();
      AppDiagnostics.instance.recordAction(
        'model',
        'download_done',
        {'id': model.id},
      );
      state = state.copyWith(
        clearActiveDownload: true,
        downloadProgress: 1.0,
        statusMessage: '已安装并启用：${model.name}',
      );
    } catch (e) {
      AppDiagnostics.instance.recordWarning(
        'model',
        'download_failed id=${model.id}: $e',
      );
      state = state.copyWith(
        clearActiveDownload: true,
        errorMessage: '下载/安装失败：$e',
      );
    }
  }

  Future<void> importArchive(String archivePath) async {
    if (state.activeDownloadModelId != null) return;
    state = state.copyWith(
      activeDownloadModelId: '__import__',
      downloadProgress: 0.1,
      statusMessage: '正在导入本地压缩包...',
      clearError: true,
    );

    try {
      final info = await _service.importFromArchiveFile(
        archivePath,
        onProgress: (p, msg) {
          state = state.copyWith(downloadProgress: p, statusMessage: msg);
        },
      );
      await _service.setSelectedModelId(info.id);
      await refresh();
      state = state.copyWith(
        clearActiveDownload: true,
        statusMessage: '已导入并启用：${info.name}',
      );
    } catch (e) {
      state = state.copyWith(
        clearActiveDownload: true,
        errorMessage: '导入失败：$e',
      );
    }
  }

  Future<void> importFiles(List<String> filePaths) async {
    if (state.activeDownloadModelId != null) return;
    state = state.copyWith(
      activeDownloadModelId: '__import__',
      downloadProgress: 0.3,
      statusMessage: '正在导入本地模型文件...',
      clearError: true,
    );

    try {
      final info = await _service.importFromFiles(filePaths);
      await _service.setSelectedModelId(info.id);
      await refresh();
      state = state.copyWith(
        clearActiveDownload: true,
        statusMessage: '已导入并启用：${info.name}',
      );
    } catch (e) {
      state = state.copyWith(
        clearActiveDownload: true,
        errorMessage: '导入失败：$e',
      );
    }
  }

  Future<void> deleteModel(String modelId) async {
    await _service.deleteModel(modelId);
    await refresh();
  }
}

final modelManagerProvider =
    NotifierProvider<ModelManagerNotifier, ModelManagerState>(
      ModelManagerNotifier.new,
    );

enum VoiceFollowStatus {
  idle,
  loadingModel,
  listening,
  noModelInstalled,
  error,
}

class VoiceFollowSessionState {
  final VoiceFollowStatus status;
  final String lastRecognizedText;
  final int activeSegmentIndex;
  final int activeLocalCharOffset;
  final int scrollTargetSegmentIndex;
  final int scrollTargetLocalCharOffset;
  final int totalSegments;
  final int matchTick;
  final int commandTick;
  final VoiceScrollCommand lastCommand;
  final String? lastCommandKeyword;
  final bool matchedRecently;
  final PacingAction pacingAction;
  final String? message;

  const VoiceFollowSessionState({
    this.status = VoiceFollowStatus.idle,
    this.lastRecognizedText = '',
    this.activeSegmentIndex = 0,
    this.activeLocalCharOffset = 0,
    this.scrollTargetSegmentIndex = 0,
    this.scrollTargetLocalCharOffset = 0,
    this.totalSegments = 0,
    this.matchTick = 0,
    this.commandTick = 0,
    this.lastCommand = VoiceScrollCommand.none,
    this.lastCommandKeyword,
    this.matchedRecently = false,
    this.pacingAction = PacingAction.idle,
    this.message,
  });

  VoiceFollowSessionState copyWith({
    VoiceFollowStatus? status,
    String? lastRecognizedText,
    int? activeSegmentIndex,
    int? activeLocalCharOffset,
    int? scrollTargetSegmentIndex,
    int? scrollTargetLocalCharOffset,
    int? totalSegments,
    int? matchTick,
    int? commandTick,
    VoiceScrollCommand? lastCommand,
    String? lastCommandKeyword,
    bool? matchedRecently,
    PacingAction? pacingAction,
    String? message,
    bool clearMessage = false,
  }) {
    return VoiceFollowSessionState(
      status: status ?? this.status,
      lastRecognizedText: lastRecognizedText ?? this.lastRecognizedText,
      activeSegmentIndex: activeSegmentIndex ?? this.activeSegmentIndex,
      activeLocalCharOffset:
          activeLocalCharOffset ?? this.activeLocalCharOffset,
      scrollTargetSegmentIndex:
          scrollTargetSegmentIndex ?? this.scrollTargetSegmentIndex,
      scrollTargetLocalCharOffset:
          scrollTargetLocalCharOffset ?? this.scrollTargetLocalCharOffset,
      totalSegments: totalSegments ?? this.totalSegments,
      matchTick: matchTick ?? this.matchTick,
      commandTick: commandTick ?? this.commandTick,
      lastCommand: lastCommand ?? this.lastCommand,
      lastCommandKeyword: lastCommandKeyword ?? this.lastCommandKeyword,
      matchedRecently: matchedRecently ?? this.matchedRecently,
      pacingAction: pacingAction ?? this.pacingAction,
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}

/// Manages the live streaming ASR session & sentence-level matching during teleprompting.
class VoiceFollowSessionNotifier extends Notifier<VoiceFollowSessionState> {
  SpeechRecognizerEngine? _engine;
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _audioSub;
  StreamSubscription<SpeechRecognitionEvent>? _eventSub;
  SegmentMatcher? _matcher;
  VoiceCommandDetector? _commandDetector;

  @override
  VoiceFollowSessionState build() {
    ref.listen(voiceCommandConfigProvider, (_, next) {
      _commandDetector?.updateConfig(next);
    });
    ref.onDispose(() {
      unawaited(stop(updateState: false));
    });
    return const VoiceFollowSessionState();
  }

  Future<void> start({
    required List<ScriptSegment> segments,
    required int initialSegmentIndex,
    int initialLocalCharOffset = 0,
  }) async {
    await stop();

    var modelState = ref.read(modelManagerProvider);
    if (modelState.isLoading || modelState.selectedModel == null) {
      await ref.read(modelManagerProvider.notifier).refresh();
      modelState = ref.read(modelManagerProvider);
    }
    final selected = modelState.selectedModel;
    if (selected == null) {
      state = VoiceFollowSessionState(
        status: VoiceFollowStatus.noModelInstalled,
        activeSegmentIndex: initialSegmentIndex,
        activeLocalCharOffset: initialLocalCharOffset,
        totalSegments: segments.length,
        message: '未安装离线语音模型，请先到「模型管理」下载或导入',
      );
      return;
    }

    state = VoiceFollowSessionState(
      status: VoiceFollowStatus.loadingModel,
      activeSegmentIndex: initialSegmentIndex,
      activeLocalCharOffset: initialLocalCharOffset,
      totalSegments: segments.length,
      message: '正在加载 ${selected.name}...',
    );

    try {
      final recorder = AudioRecorder();
      if (!await recorder.hasPermission()) {
        await recorder.dispose();
        state = VoiceFollowSessionState(
          status: VoiceFollowStatus.error,
          activeSegmentIndex: initialSegmentIndex,
          activeLocalCharOffset: initialLocalCharOffset,
          totalSegments: segments.length,
          message: '未获得麦克风权限',
        );
        return;
      }

      final modelDir = await ModelManagerService().getModelDir(selected.id);
      // Scheme A (offline Isolate). Future Scheme B (CloudAsrEngine) implements
      // the exact same SpeechRecognizerEngine interface.
      final engine = SherpaOnnxEngine(modelDir: modelDir);
      await engine.initialize();

      _matcher = SegmentMatcher(segments)
        ..syncToPosition(initialSegmentIndex, initialLocalCharOffset);
      _commandDetector = VoiceCommandDetector(
        config: ref.read(voiceCommandConfigProvider),
      );
      _engine = engine;
      _recorder = recorder;

      _eventSub = engine.events.listen(_handleRecognitionEvent);

      InputDevice? selectedDevice;
      final configuredDeviceId =
          ref.read(settingsProvider).value?.config.voiceActivationDevice;
      if (configuredDeviceId != null &&
          configuredDeviceId.isNotEmpty &&
          configuredDeviceId != 'default') {
        try {
          final devices = await recorder.listInputDevices();
          for (final d in devices) {
            if (d.id == configuredDeviceId) {
              selectedDevice = d;
              break;
            }
          }
        } catch (_) {
          // Fall back to system default microphone if enumeration fails.
        }
      }

      final pcmStream = await recorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          device: selectedDevice,
        ),
      );

      _audioSub = pcmStream.listen((chunk) {
        _engine?.feedPcm16(chunk, sampleRate: 16000);
      });

      state = VoiceFollowSessionState(
        status: VoiceFollowStatus.listening,
        activeSegmentIndex: _matcher!.currentSegmentIndex,
        activeLocalCharOffset: _matcher!.currentLocalCharOffset,
        totalSegments: segments.length,
        message: '语音跟随已就绪',
      );
      AppDiagnostics.instance.recordAction(
        'voice_follow',
        'listening',
        {'model': selected.id, 'segments': segments.length},
      );
    } catch (e) {
      AppDiagnostics.instance.recordWarning(
        'voice_follow',
        'start_failed: $e',
      );
      await stop();
      state = VoiceFollowSessionState(
        status: VoiceFollowStatus.error,
        activeSegmentIndex: initialSegmentIndex,
        activeLocalCharOffset: initialLocalCharOffset,
        totalSegments: segments.length,
        message: '启动失败：$e',
      );
    }
  }

  void _handleRecognitionEvent(SpeechRecognitionEvent event) {
    final matcher = _matcher;
    if (matcher == null) return;

    // 1. Check voice scroll commands first (pinyin + English tolerant).
    // When matched, consume as a command without advancing script matching.
    final cmdHit = _commandDetector?.detect(
      event.text,
      isEndpoint: event.isEndpoint,
    );
    if (cmdHit != null) {
      final arrow = cmdHit.command == VoiceScrollCommand.scrollUp
          ? '⬆ 回滚'
          : '⬇ 下滚';
      state = state.copyWith(
        lastRecognizedText: event.text,
        commandTick: state.commandTick + 1,
        lastCommand: cmdHit.command,
        lastCommandKeyword: cmdHit.matchedKeyword,
        message: '$arrow（${cmdHit.matchedKeyword}）',
      );
      return;
    }

    final result = matcher.updateWithRecognizedText(
      event.text,
      isEndpoint: event.isEndpoint,
    );
    state = state.copyWith(
      lastRecognizedText: event.text,
      activeSegmentIndex: result.activeSegmentIndex,
      activeLocalCharOffset: result.activeLocalCharOffset,
      scrollTargetSegmentIndex: result.scrollTargetSegmentIndex,
      scrollTargetLocalCharOffset: result.scrollTargetLocalCharOffset,
      totalSegments: result.totalSegments,
      matchTick: result.positionAdvanced ? state.matchTick + 1 : state.matchTick,
      matchedRecently: result.matched,
      pacingAction: result.action,
      clearMessage: true,
    );
  }

  /// Re-anchor bookmark after touch drag, long-press, or Bluetooth remote/keyboard scroll.
  void syncToPosition(int segmentIndex, int localCharOffset) {
    _matcher?.syncToPosition(segmentIndex, localCharOffset);
    final clampedSeg = state.totalSegments > 0
        ? segmentIndex.clamp(0, state.totalSegments - 1)
        : 0;
    state = state.copyWith(
      activeSegmentIndex: clampedSeg,
      activeLocalCharOffset: localCharOffset,
      pacingAction: PacingAction.idle,
    );
  }

  void syncToSegment(int segmentIndex) => syncToPosition(segmentIndex, 0);

  Future<void> stop({bool updateState = true}) async {
    // Capture & clear all handles synchronously before awaiting so concurrent
    // stop() calls (e.g. from parent + child dispose) never double-dispose.
    final audioSub = _audioSub;
    final eventSub = _eventSub;
    final recorder = _recorder;
    final engine = _engine;
    _audioSub = null;
    _eventSub = null;
    _recorder = null;
    _engine = null;
    _matcher = null;
    _commandDetector = null;

    try {
      await audioSub?.cancel();
    } catch (_) {}
    try {
      await eventSub?.cancel();
    } catch (_) {}
    if (recorder != null) {
      try {
        await recorder.stop();
      } catch (_) {}
      try {
        await recorder.dispose();
      } catch (_) {}
    }
    if (engine != null) {
      try {
        await engine.dispose();
      } catch (_) {}
    }
    if (updateState) {
      state = const VoiceFollowSessionState(status: VoiceFollowStatus.idle);
    }
  }
}

final voiceFollowSessionProvider =
    NotifierProvider<VoiceFollowSessionNotifier, VoiceFollowSessionState>(
      VoiceFollowSessionNotifier.new,
      dependencies: [settingsProvider],
    );
