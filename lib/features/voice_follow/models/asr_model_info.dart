enum AsrModelTier {
  lightweight,
  balanced,
  highAccuracy,
}

class AsrModelInfo {
  final String id;
  final String name;
  final String language;
  final int approxSizeMB;
  final int recommendedMinRamGB;
  final AsrModelTier tier;
  final String downloadUrl;
  final String description;
  final bool isCustomImported;

  const AsrModelInfo({
    required this.id,
    required this.name,
    required this.language,
    required this.approxSizeMB,
    required this.recommendedMinRamGB,
    required this.tier,
    required this.downloadUrl,
    required this.description,
    this.isCustomImported = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'language': language,
    'approxSizeMB': approxSizeMB,
    'recommendedMinRamGB': recommendedMinRamGB,
    'tier': tier.name,
    'downloadUrl': downloadUrl,
    'description': description,
    'isCustomImported': isCustomImported,
  };

  factory AsrModelInfo.fromJson(Map<String, dynamic> json) => AsrModelInfo(
    id: json['id'] as String,
    name: json['name'] as String,
    language: json['language'] as String? ?? '中文',
    approxSizeMB: json['approxSizeMB'] as int? ?? 0,
    recommendedMinRamGB: json['recommendedMinRamGB'] as int? ?? 4,
    tier: AsrModelTier.values.firstWhere(
      (t) => t.name == json['tier'],
      orElse: () => AsrModelTier.balanced,
    ),
    downloadUrl: json['downloadUrl'] as String? ?? '',
    description: json['description'] as String? ?? '',
    isCustomImported: json['isCustomImported'] as bool? ?? true,
  );
}

/// Curated official k2-fsa/sherpa-onnx streaming transducer models.
const List<AsrModelInfo> kBuiltInAsrModels = [
  AsrModelInfo(
    id: 'sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23',
    name: '轻量中文流式 (Zipformer 14M)',
    language: '中文',
    approxSizeMB: 22,
    recommendedMinRamGB: 4,
    tier: AsrModelTier.lightweight,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23.tar.bz2',
    description: '体积小、内存占用极低、响应快，适合 4–6GB 内存及中端机型（如骁龙 7 系）。',
  ),
  AsrModelInfo(
    id: 'sherpa-onnx-streaming-zipformer-bilingual-zh-en-2023-02-20',
    name: '均衡中英双语 (Zipformer Bilingual)',
    language: '中文 / 英文',
    approxSizeMB: 78,
    recommendedMinRamGB: 6,
    tier: AsrModelTier.balanced,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-bilingual-zh-en-2023-02-20.tar.bz2',
    description: '支持中英混读，准确率与速度均衡，适合 6–8GB 内存中高端机型。',
  ),
  AsrModelInfo(
    id: 'sherpa-onnx-streaming-zipformer-zh-int8-2025-06-30',
    name: '高精度中文流式 (Zipformer 2025 int8)',
    language: '中文',
    approxSizeMB: 115,
    recommendedMinRamGB: 8,
    tier: AsrModelTier.highAccuracy,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-zh-int8-2025-06-30.tar.bz2',
    description: '2025 新版量化高精度中文流式模型，适合 8GB 以上内存及旗舰机型。',
  ),
];
