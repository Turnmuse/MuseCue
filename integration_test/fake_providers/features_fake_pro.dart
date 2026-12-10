import 'package:material_ui/material_ui.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/core/disabled_feature_screen_state.dart';
import 'package:musecue/providers/app_features.dart';
import 'package:musecue/providers/feature_provider.dart';
import 'package:musecue/ui/widgets/feature_version_popup_content.dart';

class FeaturesFakePro extends Features {
  @override
  AppFeatures build() {
    return AppFeatures(
      kAllFeatures,
      FeatureKind.paidVersion,
      "HomeScreen.PaidVersion",
    );
  }

  // No implementation for fake pro
  @override
  Future<bool> bootstrap() => Future.value(true);

  // No implementation for fake pro
  @override
  Future<bool> buyPro() => Future.value(true);

  // No implementation for fake pro
  @override
  Future<bool> restorePurchase() => Future.value(true);

  // No implementation for fake pro
  @override
  Widget getPurchaseScreen(DisabledFeatureScreenRouterExtra? extra) =>
      SizedBox.shrink();

  @override
  Widget Function(BuildContext) getFeaturePopup() =>
      (context) => ProFeatureVersionPopupContent();
}
