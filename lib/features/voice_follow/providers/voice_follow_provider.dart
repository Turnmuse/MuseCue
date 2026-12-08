import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiefprompt/features/voice_follow/engine/sherpa_onnx_engine.dart';
import 'package:tiefprompt/features/voice_follow/engine/speech_recognizer_engine.dart';
import 'package:tiefprompt/features/voice_follow/matching/script_matcher.dart';
import 'package:tiefprompt/features/voice_follow/models/asr_model_info.dart';
import 'package:tiefprompt/features/voice_follow/models/scroll_mode.dart';
import 'package:tiefprompt/features/voice_follow/services/device_profiler.dart';
import 'package:tiefprompt/features/voice_follow/services/model_manager_service.dart';
import 'package:tiefprompt/providers/settings_provider.dart';

const _kScrollModePrefKey = 'prompter_scroll_mode';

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

  const ModelManagerState({
    this.isLoading = true,
    this.deviceProfile,
    this.allModels = kBuiltInAsrModels,
    this.installedIds = const {},
    this.selectedModelId,
    this.activeDownloadModelId,
    this.downloadProgress = 0.0,
    this.statusMessage = '',
    this.errorMessage,
  });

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
    );
  }
}

class ModelManagerNotifier extends Notifier<ModelManagerState> {
  final _service = ModelManagerService();

  @override
  ModelManagerState build() {
    Future.microtask(refresh);
    return const ModelManagerState();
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

    state = state.copyWith(
      isLoading: false,
      deviceProfile: profile,
      allModels: all,
      installedIds: installed,
      selectedModelId: selected,
      clearSelectedModel: selected == null,
      clearError: true,
    );
  }

  Future<void> selectModel(String modelId) async {
    if (!state.installedIds.contains(modelId)) return;
    await _service.setSelectedModelId(modelId);
    state = state.copyWith(selectedModelId: modelId, clearError: true);
  }

  Future<void> downloadModel(AsrModelInfo model) async {
    if (state.activeDownloadModelId != null) return;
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
      state = state.copyWith(
        clearActiveDownload: true,
        downloadProgress: 1.0,
        statusMessage: '已安装并启用：${model.name}',
      );
    } catch (e) {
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
  final int targetCharOffset;
  final int matchTick;
  final bool matchedRecently;
  final String? message;

  const VoiceFollowSessionState({
    this.status = VoiceFollowStatus.idle,
    this.lastRecognizedText = '',
    this.targetCharOffset = 0,
    this.matchTick = 0,
    this.matchedRecently = false,
    this.message,
  });

  VoiceFollowSessionState copyWith({
    VoiceFollowStatus? status,
    String? lastRecognizedText,
    int? targetCharOffset,
    int? matchTick,
    bool? matchedRecently,
    String? message,
    bool clearMessage = false,
  }) {
    return VoiceFollowSessionState(
      status: status ?? this.status,
      lastRecognizedText: lastRecognizedText ?? this.lastRecognizedText,
      targetCharOffset: targetCharOffset ?? this.targetCharOffset,
      matchTick: matchTick ?? this.matchTick,
      matchedRecently: matchedRecently ?? this.matchedRecently,
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}

/// Manages the live streaming ASR session & script matching during teleprompting.
class VoiceFollowSessionNotifier extends Notifier<VoiceFollowSessionState> {
  SpeechRecognizerEngine? _engine;
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _audioSub;
  StreamSubscription<SpeechRecognitionEvent>? _eventSub;
  ScriptMatcher? _matcher;

  @override
  VoiceFollowSessionState build() {
    ref.onDispose(() {
      unawaited(stop(updateState: false));
    });
    return const VoiceFollowSessionState();
  }

  Future<void> start({
    required String scriptText,
    required int initialCharOffset,
  }) async {
    await stop();

    final modelState = ref.read(modelManagerProvider);
    final selected = modelState.selectedModel;
    if (selected == null) {
      state = const VoiceFollowSessionState(
        status: VoiceFollowStatus.noModelInstalled,
        message: '未安装离线语音模型，请先到「模型管理」下载或导入',
      );
      return;
    }

    state = VoiceFollowSessionState(
      status: VoiceFollowStatus.loadingModel,
      targetCharOffset: initialCharOffset,
      message: '正在加载 ${selected.name}...',
    );

    try {
      final recorder = AudioRecorder();
      if (!await recorder.hasPermission()) {
        await recorder.dispose();
        state = const VoiceFollowSessionState(
          status: VoiceFollowStatus.error,
          message: '未获得麦克风权限',
        );
        return;
      }

      final modelDir = await ModelManagerService().getModelDir(selected.id);
      // Scheme A (offline). In the future, a factory can return Scheme B (CloudAsrEngine)
      // implementing the exact same SpeechRecognizerEngine interface.
      final engine = SherpaOnnxEngine(modelDir: modelDir, numThreads: 2);
      await engine.initialize();

      _matcher = ScriptMatcher(scriptText)..syncToOrigOffset(initialCharOffset);
      _engine = engine;
      _recorder = recorder;

      _eventSub = engine.events.listen(_handleRecognitionEvent);

      final pcmStream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );

      _audioSub = pcmStream.listen((chunk) {
        _engine?.feedPcm16(chunk, sampleRate: 16000);
      });

      state = VoiceFollowSessionState(
        status: VoiceFollowStatus.listening,
        targetCharOffset: initialCharOffset,
        message: '语音跟随已就绪',
      );
    } catch (e) {
      await stop();
      state = VoiceFollowSessionState(
        status: VoiceFollowStatus.error,
        message: '启动失败：$e',
      );
    }
  }

  void _handleRecognitionEvent(SpeechRecognitionEvent event) {
    final matcher = _matcher;
    if (matcher == null) return;

    final result = matcher.updateWithRecognizedText(event.text);
    state = state.copyWith(
      lastRecognizedText: event.text,
      targetCharOffset: result.matched
          ? result.origCharOffset
          : state.targetCharOffset,
      matchTick: result.matched ? state.matchTick + 1 : state.matchTick,
      matchedRecently: result.matched,
      clearMessage: true,
    );
  }

  /// Called when the user manually scrolls the script with their finger.
  void syncCursorFromUserCharOffset(int charOffset) {
    _matcher?.syncToOrigOffset(charOffset);
  }

  Future<void> stop({bool updateState = true}) async {
    await _audioSub?.cancel();
    _audioSub = null;
    await _eventSub?.cancel();
    _eventSub = null;
    try {
      await _recorder?.stop();
    } catch (_) {}
    await _recorder?.dispose();
    _recorder = null;
    await _engine?.dispose();
    _engine = null;
    _matcher = null;
    if (updateState) {
      state = const VoiceFollowSessionState(status: VoiceFollowStatus.idle);
    }
  }
}

final voiceFollowSessionProvider =
    NotifierProvider<VoiceFollowSessionNotifier, VoiceFollowSessionState>(
      VoiceFollowSessionNotifier.new,
    );
