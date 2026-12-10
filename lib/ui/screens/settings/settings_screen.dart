import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:musecue/core/utilities.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/features/voice_follow/ui/model_manager_screen.dart';
import 'package:musecue/ui/widgets/async_settings_builder.dart';
import 'package:musecue/ui/widgets/safe_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/providers/feature_provider.dart';
import 'package:musecue/providers/settings_provider.dart';
import 'package:musecue/ui/widgets/app_settings.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final featureKind = ref.watch(featuresProvider).featureKind;

    final supportsDynamicColors =
        Platform.isAndroid ||
        Platform.isMacOS ||
        Platform.isWindows ||
        Platform.isLinux;

    final title = context.tr("SettingsScreen.title");

    return AsyncSettingsBuilder(
      state: settings,
      screenTitle: title,
      builder: (ref, value) => SafeScaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(
          children: [
            DropdownAppSetting<Locale>(
              key: const Key(
                "SettingsScreen.DropdownAppSetting_DefaultLanguage",
              ),
              feature: Feature.appLanguage,
              value: context.locale,
              displayText: context.tr(
                "SettingsScreen.DropdownAppSetting_DefaultLanguage",
              ),
              onValueChanged: (updatedValue) {
                context.setLocale(updatedValue);
              },
              values: kSupportedLocales,
            ),
            LinkAppSetting(
              key: const Key("SettingsScreen.DisplaySettings"),
              displayText: context.tr("SettingsScreen.DisplaySettings.Title"),
              feature: Feature.displaySettings,
              value: "/settings/display",
            ),
            LinkAppSetting(
              key: const Key("SettingsScreen.TextSettings"),
              displayText: context.tr("SettingsScreen.TextSettings"),
              feature: Feature.textSettings,
              value: "/settings/text",
            ),
            LinkAppSetting(
              key: const Key("SettingsScreen.ScrollSettings"),
              displayText: context.tr("SettingsScreen.ScrollSettings.Title"),
              feature: Feature.scrollSettings,
              value: "/settings/scroll",
            ),
            ListTile(
              key: const Key("SettingsScreen.VoiceFollowModels"),
              leading: const Icon(Icons.record_voice_over_outlined),
              title: const Text("离线语音模型管理"),
              subtitle: Text(
                ref.watch(modelManagerProvider).selectedModel?.name ??
                    "下载或本地导入离线语音跟随模型",
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ModelManagerScreen(),
                ),
              ),
            ),
            LinkAppSetting(
              key: const Key("SettingsScreen.KeybindingsSettings"),
              displayText: context.tr(
                "SettingsScreen.KeybindingsSettings.Title",
              ),
              feature: Feature.keybindings,
              value: "/settings/keybindings",
            ),
            DropdownAppSetting<ThemeMode>(
              key: const Key("SettingsScreen.DropdownAppSetting_Theme"),
              feature: Feature.appTheme,
              value: value.themeMode,
              displayText: context.tr(
                "SettingsScreen.DropdownAppSetting_Theme",
              ),
              onValueChanged: (updatedValue) {
                ref.read(settingsProvider.notifier).setThemeMode(updatedValue);
              },
              values: ThemeMode.values
                  .map(
                    (mode) => (
                      context.tr(
                        "SettingsScreen.DropdownAppSetting_Theme_${mode.name}",
                      ),
                      mode,
                    ),
                  )
                  .toList(),
            ),
            ColorAppSetting(
              key: const Key("SettingsScreen.ColorAppSetting_AppPrimaryColor"),
              feature: Feature.primaryAppColor,
              value: value.appPrimaryColor,
              displayText: context.tr(
                "SettingsScreen.ColorAppSetting_AppPrimaryColor",
              ),
              onValueChanged: (updatedValue) => ref
                  .read(settingsProvider.notifier)
                  .setAppPrimaryColor(updatedValue),
              enabled: !value.useSystemColors,
            ),
            if (supportsDynamicColors)
              BooleanAppSetting(
                key: const Key(
                  "SettingsScreen.BooleanAppSetting_UseSystemColors",
                ),
                feature: Feature.useSystemColors,
                value: value.useSystemColors,
                displayText: context.tr(
                  "SettingsScreen.BooleanAppSetting_UseSystemColors",
                ),
                onValueChanged: (updatedValue) => ref
                    .read(settingsProvider.notifier)
                    .setUseSystemColors(updatedValue),
              ),
            LinkAppSetting(
              key: const Key("SettingsScreen.SettingsRestore"),
              displayText: context.tr("SettingsScreen.SettingsRestore.Title"),
              feature: Feature.settingsRestore,
              value: "/settings/settingsrestore",
            ),
            if (featureKind == FeatureKind.freeVersion ||
                featureKind == FeatureKind.paidVersion)
              ListTile(
                key: const Key("SettingsScreen.RestorePurchases"),
                title: Text(context.tr("SettingsScreen.RestorePurchases")),
                leading: Icon(Icons.restore),
                onTap: () {
                  ref.read(featuresProvider.notifier).restorePurchase();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        context.tr("SettingsScreen.RestorePurchases_Snackbar"),
                      ),
                    ),
                  );
                },
              ),
            ListTile(
              key: const Key("SettingsScreen.ViewLogs"),
              leading: const Icon(Icons.bug_report_outlined),
              title: Text(context.tr("SettingsScreen.ViewLogs")),
              onTap: () => context.push('/settings/logs'),
            ),
            const Divider(),
            ListTile(
              key: const Key("SettingsScreen.SourceCode"),
              leading: const Icon(Icons.code),
              title: Text(context.tr("HomeScreen.IconButton_SourceCode")),
              onTap: () => launchUrlFromString(kRepoUrl),
            ),
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (buildContext, packageInfo) => ListTile(
                key: const Key("SettingsScreen.About"),
                leading: const Icon(Icons.info_outline),
                title: Text(context.tr("HomeScreen.IconButton_About")),
                subtitle: packageInfo.hasData
                    ? Text(
                        "v${packageInfo.data!.version} (Build ${packageInfo.data!.buildNumber})",
                      )
                    : null,
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: context.tr("title"),
                  applicationIcon: Image.asset(
                    Theme.of(context).brightness == Brightness.dark
                        ? 'assets/images/musecue_logo_transparent_white.png'
                        : 'assets/images/musecue_logo_transparent_black.png',
                    width: 48,
                    height: 48,
                    fit: BoxFit.contain,
                  ),
                  applicationLegalese:
                      "${context.tr("copyright")}\n${context.tr("credits")}",
                  applicationVersion:
                      "${packageInfo.data?.version} (Build ${packageInfo.data?.buildNumber})",
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Text(
                            context.tr("Brand.Slogan"),
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            context.tr("Brand.Tagline"),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const Divider(height: 20),
                          Text(context.tr("AboutDialog.Text_PrivacyText")),
                          ElevatedButton(
                            onPressed: () =>
                                launchUrlFromString(kPrivacyPolicyUrl),
                            child: Text(
                              context.tr("AboutDialog.ElevatedButton_Privacy"),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(),
            ListTile(
              key: const Key("SettingsScreen.ListTile_Reset"),
              hoverColor: const Color.fromARGB(255, 255, 175, 169),
              title: Text(context.tr("SettingsScreen.ListTile_Reset")),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(context.tr("SettingsScreen.Reset_Warning")),
                    icon: Icon(
                      Icons.warning_amber_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    actions: [
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(context.tr("SettingsScreen.Abort")),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.error,
                          foregroundColor: Theme.of(context)
                              .colorScheme
                              .onError,
                        ),
                        onPressed: () {
                          ref.read(settingsProvider.notifier).resetSettings();
                          Navigator.pop(context);
                        },
                        child: Text(context.tr("SettingsScreen.Confirm")),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
