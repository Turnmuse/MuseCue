import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:talker/talker.dart';

part 'fonts.freezed.dart';

@freezed
abstract class MuseCueFontsVariant with _$MuseCueFontsVariant {
  factory MuseCueFontsVariant({
    required int weight,
    required FontStyle fontStyle,
    required Future<ByteData> Function() load,
    String? originalFileName,
    @Default(false) bool isVariable,
    @Default(null) (int, int)? weightRange,
  }) = _MuseCueFontsVariant;
}

@freezed
abstract class MuseCueFontsFile with _$MuseCueFontsFile {
  factory MuseCueFontsFile({
    required String name,
    required List<MuseCueFontsVariant> variants,
    @Default(false) bool isBuiltIn,
  }) = _MuseCueFontsFile;
}

List<MuseCueFontsVariant> getSortedVariants(
  List<MuseCueFontsVariant> variants,
) {
  final sorted = [...variants];
  sorted.sort((a, b) {
    if (a.weight != b.weight) {
      return a.weight.compareTo(b.weight);
    }
    return a.fontStyle.index.compareTo(b.fontStyle.index);
  });
  return sorted;
}

Future<void> registerFont(MuseCueFontsFile file, Talker talker) async {
  String variantLogs = '';

  for (final variant in file.variants) {
    variantLogs += "${_logVariantDetails(file.name, variant)}\n";

    final fontLoader = FontLoader(file.name);
    fontLoader.addFont(variant.load());
    await fontLoader.load();
  }

  talker.debug(variantLogs);
}

String _logVariantDetails(String fileName, MuseCueFontsVariant variant) {
  return "  Registering variant for font family $fileName:\n"
      "    Weight: ${variant.weight}, Style: ${variant.fontStyle}\n"
      "    Original File Name: ${variant.originalFileName}\n"
      "    Is Variable: ${variant.isVariable}\n"
      "    Weight Range: ${variant.weightRange}.";
}
