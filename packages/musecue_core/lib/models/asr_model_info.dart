enum AsrModelTier {
  lightweight,
  balanced,
  highAccuracy,
  desktopPro,
}

enum AsrModelArchitecture {
  transducer,
  paraformer,
}

class ModelMirrorSource {
  final String name;
  final String url;
  final bool isOfficial;

  const ModelMirrorSource({
    required this.name,
    required this.url,
    this.isOfficial = false,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'url': url,
        'isOfficial': isOfficial,
      };

  factory ModelMirrorSource.fromJson(Map<String, dynamic> json) =>
      ModelMirrorSource(
        name: json['name'] as String? ?? '下载源',
        url: json['url'] as String? ?? '',
        isOfficial: json['isOfficial'] as bool? ?? false,
      );
}

List<ModelMirrorSource> buildChinaMirrorSources(String officialGithubUrl) {
  return [
    ModelMirrorSource(
      name: '国内镜像 1 · GHFast 加速',
      url: 'https://ghfast.top/$officialGithubUrl',
    ),
    ModelMirrorSource(
      name: '国内镜像 2 · GHProxy 加速',
      url: 'https://gh-proxy.com/$officialGithubUrl',
    ),
    ModelMirrorSource(
      name: '国内镜像 3 · GHProxyNet 加速',
      url: 'https://ghproxy.net/$officialGithubUrl',
    ),
    ModelMirrorSource(
      name: '国内镜像 4 · WgetLa 加速',
      url: 'https://wget.la/$officialGithubUrl',
    ),
    ModelMirrorSource(
      name: 'GitHub 官方直连',
      url: officialGithubUrl,
      isOfficial: true,
    ),
  ];
}

class AsrModelInfo {
  final String id;
  final String name;
  final String language;
  final int approxSizeMB;
  final int recommendedMinRamGB;
  final AsrModelTier tier;
  final AsrModelArchitecture architecture;
  final bool desktopRecommended;
  final List<ModelMirrorSource> downloadSources;
  final String description;
  final bool isCustomImported;

  const AsrModelInfo({
    required this.id,
    required this.name,
    required this.language,
    required this.approxSizeMB,
    required this.recommendedMinRamGB,
    required this.tier,
    this.architecture = AsrModelArchitecture.transducer,
    this.desktopRecommended = false,
    this.downloadSources = const [],
    String? downloadUrl,
    required this.description,
    this.isCustomImported = false,
  }) : _legacyDownloadUrl = downloadUrl;

  final String? _legacyDownloadUrl;

  String get downloadUrl {
    if (downloadSources.isNotEmpty) return downloadSources.first.url;
    return _legacyDownloadUrl ?? '';
  }

  List<ModelMirrorSource> get effectiveSources {
    if (downloadSources.isNotEmpty) return downloadSources;
    if (_legacyDownloadUrl != null && _legacyDownloadUrl.isNotEmpty) {
      return [
        ModelMirrorSource(
          name: '默认下载源',
          url: _legacyDownloadUrl,
          isOfficial: true,
        ),
      ];
    }
    return const [];
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'language': language,
        'approxSizeMB': approxSizeMB,
        'recommendedMinRamGB': recommendedMinRamGB,
        'tier': tier.name,
        'architecture': architecture.name,
        'desktopRecommended': desktopRecommended,
        'downloadUrl': downloadUrl,
        'downloadSources': downloadSources.map((s) => s.toJson()).toList(),
        'description': description,
        'isCustomImported': isCustomImported,
      };

  factory AsrModelInfo.fromJson(Map<String, dynamic> json) {
    final rawSources = json['downloadSources'];
    List<ModelMirrorSource> sources = const [];
    if (rawSources is List && rawSources.isNotEmpty) {
      sources = rawSources
          .whereType<Map<String, dynamic>>()
          .map(ModelMirrorSource.fromJson)
          .where((s) => s.url.isNotEmpty)
          .toList();
    } else {
      final legacyUrl = json['downloadUrl'] as String? ?? '';
      if (legacyUrl.isNotEmpty) {
        sources = [
          ModelMirrorSource(
            name: '默认下载源',
            url: legacyUrl,
            isOfficial: true,
          ),
        ];
      }
    }

    return AsrModelInfo(
      id: json['id'] as String,
      name: json['name'] as String,
      language: json['language'] as String? ?? '中文',
      approxSizeMB: json['approxSizeMB'] as int? ?? 0,
      recommendedMinRamGB: json['recommendedMinRamGB'] as int? ?? 4,
      tier: AsrModelTier.values.firstWhere(
        (t) => t.name == json['tier'],
        orElse: () => AsrModelTier.balanced,
      ),
      architecture: AsrModelArchitecture.values.firstWhere(
        (a) => a.name == json['architecture'],
        orElse: () => AsrModelArchitecture.transducer,
      ),
      desktopRecommended: json['desktopRecommended'] as bool? ?? false,
      downloadSources: sources,
      description: json['description'] as String? ?? '',
      isCustomImported: json['isCustomImported'] as bool? ?? true,
    );
  }
}

/// Curated official k2-fsa/sherpa-onnx streaming ASR models with ordered
/// China-friendly mirror fallbacks + GitHub official direct fallback.
final List<AsrModelInfo> kBuiltInAsrModels = [
  AsrModelInfo(
    id: 'sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23',
    name: '轻量中文流式 (Zipformer 14M)',
    language: '中文',
    approxSizeMB: 71,
    recommendedMinRamGB: 4,
    tier: AsrModelTier.lightweight,
    architecture: AsrModelArchitecture.transducer,
    downloadSources: buildChinaMirrorSources(
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23.tar.bz2',
    ),
    description: '体积小、内存占用极低、响应快，适合 4–6GB 内存及中端移动机型。',
  ),
  AsrModelInfo(
    id: 'sherpa-onnx-streaming-zipformer-bilingual-zh-en-2023-02-20',
    name: '均衡中英双语 (Zipformer Bilingual)',
    language: '中文 / 英文',
    approxSizeMB: 488,
    recommendedMinRamGB: 6,
    tier: AsrModelTier.balanced,
    architecture: AsrModelArchitecture.transducer,
    downloadSources: buildChinaMirrorSources(
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-bilingual-zh-en-2023-02-20.tar.bz2',
    ),
    description: '支持中英混读，准确率与速度均衡，适合 6–8GB 内存中高端机型。',
  ),
  AsrModelInfo(
    id: 'sherpa-onnx-streaming-zipformer-zh-int8-2025-06-30',
    name: '高精度中文流式 (Zipformer 2025 int8)',
    language: '中文',
    approxSizeMB: 126,
    recommendedMinRamGB: 8,
    tier: AsrModelTier.highAccuracy,
    architecture: AsrModelArchitecture.transducer,
    downloadSources: buildChinaMirrorSources(
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-zh-int8-2025-06-30.tar.bz2',
    ),
    description: '2025 新版量化高精度中文流式模型，适合 8GB 以上内存旗舰机型或电脑端。',
  ),
  AsrModelInfo(
    id: 'sherpa-onnx-streaming-paraformer-bilingual-zh-en',
    name: '桌面旗舰中英双语 (Paraformer Bilingual)',
    language: '中文 / 英文',
    approxSizeMB: 999,
    recommendedMinRamGB: 8,
    tier: AsrModelTier.desktopPro,
    architecture: AsrModelArchitecture.paraformer,
    desktopRecommended: true,
    downloadSources: buildChinaMirrorSources(
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-paraformer-bilingual-zh-en.tar.bz2',
    ),
    description: '桌面端优先推荐：流式 Paraformer 大参数中英双语模型，复杂术语与快语速识别更稳。',
  ),
];
