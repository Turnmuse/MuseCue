import 'package:drift/drift.dart';
import 'package:material_ui/material_ui.dart' hide Table;
import 'package:flutter/services.dart';
import 'package:musecue/core/fonts.dart';
import 'package:musecue/models/custom_font_model.drift.dart';

class CustomFontModel extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get originalFileName => text()();

  TextColumn get familyName => text()();
  // NOTE: Records default weight for variable fonts
  IntColumn get weight => integer()();
  BoolColumn get isItalic => boolean().withDefault(const Constant(false))();
  BoolColumn get isVariableWeight =>
      boolean().withDefault(const Constant(false))();
  // NOTE: For variable fonts, the min and max weight values
  //       Should only be set when isVariable is true
  IntColumn get weightMin => integer().nullable()();
  IntColumn get weightMax => integer().nullable()();
  BlobColumn get data => blob()();
}

class CustomFontModelHelpers {
  static Future<MuseCueFontsFile> variantsToFontsFile(
    String familyName,
    List<CustomFontModelData> variants,
  ) async => MuseCueFontsFile(
    name: familyName,
    variants: getSortedVariants(
      variants.map(_customFontModelToFontVariant).toList(),
    ),
  );

  static MuseCueFontsVariant _customFontModelToFontVariant(
    CustomFontModelData font,
  ) => MuseCueFontsVariant(
    weight: font.weight,
    fontStyle: font.isItalic ? FontStyle.italic : FontStyle.normal,
    originalFileName: font.originalFileName,
    isVariable: font.isVariableWeight,
    weightRange: font.isVariableWeight
        ? (font.weightMin!, font.weightMax!)
        : null,
    load: () => Future.value(ByteData.view(font.data.buffer)),
  );
}
