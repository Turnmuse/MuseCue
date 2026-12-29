import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/core/utilities.dart';
import 'package:musecue/features/mcp/mcp_provider.dart';
import 'package:musecue/features/mcp/ui/mcp_settings_screen.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/features/voice_follow/ui/model_manager_screen.dart';
import 'package:musecue/features/web_remote/providers/web_remote_provider.dart';
import 'package:musecue/features/web_remote/ui/web_remote_screen.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/feature_provider.dart';
import 'package:musecue/providers/settings_provider.dart';
import 'package:musecue/ui/desktop/desktop_window_settings_screen.dart';
import 'package:musecue/ui/theme/musecue_design.dart';
import 'package:musecue/ui/widgets/app_settings.dart';
import 'package:musecue/ui/widgets/async_settings_builder.dart';
import 'package:musecue/ui/widgets/background_download_banner.dart';
import 'package:package_info_plus/package_info_plus.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  // Theme switching controls are temporarily hidden while the unified dark
  // luminous design is active; set to true to re-enable in the future.
  static const bool _showThemeSettings = false;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final featureKind = ref.watch(featuresProvider).featureKind;
    final selectedModelName = ref.watch(modelManagerProvider).selectedModel?.name;
    final webRemote = ref.watch(webRemoteProvider);
    final isDesktop = PlatformCapabilities.isDesktop;
    final desktopWin = isDesktop ? ref.watch(desktopWindowProvider) : null;
    final mcpState = isDesktop ? ref.watch(mcpServerProvider) : null;

    final supportsDynamicColors =
        Platform.isAndroid ||
        Platform.isMacOS ||
        Platform.isWindows ||
        Platform.isLinux;

    final title = context.tr("SettingsScreen.title");

    return AsyncSettingsBuilder(
      state: settings,
      screenTitle: title,
      builder: (ref, value) => MuseCuePageScaffold(
        title: title,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            const BackgroundModelDownloadBanner(
              margin: EdgeInsets.fromLTRB(0, 4, 0, 10),
            ),

            // 1. Teleprompter Core Settings
            const MuseCueSectionHeader(
              "提词核心设置",
              padding: EdgeInsets.fromLTRB(6, 8, 6, 8),
            ),
            MuseCueCard(
              child: Column(
                children: [
                  LinkAppSetting(
                    key: const Key("SettingsScreen.DisplaySettings"),
                    displayText: context.tr(
                      "SettingsScreen.DisplaySettings.Title",
                    ),
                    feature: Feature.displaySettings,
                    value: "/settings/display",
                    leadingIcon: Icons.display_settings_rounded,
                    leadingColor: MuseCueColors.accentSky,
                  ),
                  const MuseCueCardDivider(),
                  LinkAppSetting(
                    key: const Key("SettingsScreen.TextSettings"),
                    displayText: context.tr("SettingsScreen.TextSettings"),
                    feature: Feature.textSettings,
                    value: "/settings/text",
                    leadingIcon: Icons.text_fields_rounded,
                    leadingColor: MuseCueColors.accentViolet,
                  ),
                  const MuseCueCardDivider(),
                  LinkAppSetting(
                    key: const Key("SettingsScreen.ScrollSettings"),
                    displayText: context.tr(
                      "SettingsScreen.ScrollSettings.Title",
                    ),
                    feature: Feature.scrollSettings,
                    value: "/settings/scroll",
                    leadingIcon: Icons.swap_vert_rounded,
                    leadingColor: MuseCueColors.accentIndigo,
                  ),
                  const MuseCueCardDivider(),
                  ListTile(
                    key: const Key("SettingsScreen.VoiceFollowModels"),
                    leading: const MuseCueIconBadge(
                      icon: Icons.record_voice_over_rounded,
                      color: MuseCueColors.success,
                    ),
                    title: const Text(
                      "离线语音模型管理",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      selectedModelName ?? "下载或本地导入离线语音跟随模型",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: Colors.white.withAlpha(110),
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ModelManagerScreen(),
                      ),
                    ),
                  ),
                  const MuseCueCardDivider(),
                  ListTile(
                    key: const Key("SettingsScreen.WebRemote"),
                    leading: MuseCueIconBadge(
                      icon: Icons.devices_rounded,
                      color: webRemote.isRunning
                          ? MuseCueColors.success
                          : MuseCueColors.accentSky,
                    ),
                    title: const Text(
                      "局域网导演遥控",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      webRemote.isRunning
                          ? "${webRemote.primaryUrl ?? ''} · ${webRemote.connectedClients} 台已连接"
                          : "手机、平板或电脑浏览器遥控与传稿",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: Colors.white.withAlpha(110),
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const WebRemoteScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Desktop & AI Extensions (PC only)
            if (isDesktop && (desktopWin != null || mcpState != null)) ...[
              const MuseCueSectionHeader("桌面与扩展能力"),
              MuseCueCard(
                child: Column(
                  children: [
                    if (desktopWin != null)
                      ListTile(
                        key: const Key("SettingsScreen.DesktopWindow"),
                        leading: const MuseCueIconBadge(
                          icon: Icons.picture_in_picture_alt_rounded,
                          color: MuseCueColors.accentViolet,
                        ),
                        title: const Text(
                          "桌面窗口与悬浮设置",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          switch (desktopWin.mode) {
                            DesktopWindowMode.normal => "当前默认：标准窗口",
                            DesktopWindowMode.floating => "当前默认：自由悬浮窗",
                            DesktopWindowMode.topDocked => "当前默认：顶部吸附（贴合摄像头）",
                          },
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: Colors.white.withAlpha(110),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DesktopWindowSettingsScreen(),
                          ),
                        ),
                      ),
                    if (desktopWin != null && mcpState != null)
                      const MuseCueCardDivider(),
                    if (mcpState != null)
                      ListTile(
                        key: const Key("SettingsScreen.McpServer"),
                        leading: MuseCueIconBadge(
                          icon: Icons.hub_rounded,
                          color: mcpState.isRunning
                              ? MuseCueColors.success
                              : MuseCueColors.accentIndigo,
                        ),
                        title: const Text(
                          "AI / MCP 本地控制",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          mcpState.isRunning
                              ? "运行中 · ${mcpState.endpointUrl}"
                              : "已关闭 · 点击开启本机 MCP 接口",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: Colors.white.withAlpha(110),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const McpSettingsScreen(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],

            // 3. Control & System Settings
            const MuseCueSectionHeader("操控与系统设置"),
            MuseCueCard(
              child: Column(
                children: [
                  LinkAppSetting(
                    key: const Key("SettingsScreen.KeybindingsSettings"),
                    displayText: context.tr(
                      "SettingsScreen.KeybindingsSettings.Title",
                    ),
                    feature: Feature.keybindings,
                    value: "/settings/keybindings",
                    leadingIcon: Icons.keyboard_rounded,
                    leadingColor: MuseCueColors.accentSky,
                  ),
                  const MuseCueCardDivider(),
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
                  if (_showThemeSettings) ...[
                    const MuseCueCardDivider(),
                    DropdownAppSetting<ThemeMode>(
                      key: const Key("SettingsScreen.DropdownAppSetting_Theme"),
                      feature: Feature.appTheme,
                      value: value.themeMode,
                      displayText: context.tr(
                        "SettingsScreen.DropdownAppSetting_Theme",
                      ),
                      onValueChanged: (updatedValue) {
                        ref
                            .read(settingsProvider.notifier)
                            .setThemeMode(updatedValue);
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
                    const MuseCueCardDivider(),
                    ColorAppSetting(
                      key: const Key(
                        "SettingsScreen.ColorAppSetting_AppPrimaryColor",
                      ),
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
                    if (supportsDynamicColors) ...[
                      const MuseCueCardDivider(),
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
                    ],
                  ],
                ],
              ),
            ),

            // 4. Data & Diagnostics
            const MuseCueSectionHeader("数据与维护"),
            MuseCueCard(
              child: Column(
                children: [
                  LinkAppSetting(
                    key: const Key("SettingsScreen.SettingsRestore"),
                    displayText: context.tr(
                      "SettingsScreen.SettingsRestore.Title",
                    ),
                    feature: Feature.settingsRestore,
                    value: "/settings/settingsrestore",
                    leadingIcon: Icons.backup_rounded,
                    leadingColor: MuseCueColors.accentIndigo,
                  ),
                  if (PlatformCapabilities.isMobile &&
                      (featureKind == FeatureKind.freeVersion ||
                          featureKind == FeatureKind.paidVersion)) ...[
                    const MuseCueCardDivider(),
                    ListTile(
                      key: const Key("SettingsScreen.RestorePurchases"),
                      leading: const MuseCueIconBadge(
                        icon: Icons.restore_rounded,
                        color: MuseCueColors.warning,
                      ),
                      title: Text(
                        context.tr("SettingsScreen.RestorePurchases"),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: Colors.white.withAlpha(110),
                      ),
                      onTap: () {
                        ref.read(featuresProvider.notifier).restorePurchase();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.tr(
                                "SettingsScreen.RestorePurchases_Snackbar",
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const MuseCueCardDivider(),
                  ListTile(
                    key: const Key("SettingsScreen.ViewLogs"),
                    leading: const MuseCueIconBadge(
                      icon: Icons.bug_report_rounded,
                      color: MuseCueColors.warning,
                    ),
                    title: Text(
                      context.tr("SettingsScreen.ViewLogs"),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: Colors.white.withAlpha(110),
                    ),
                    onTap: () => context.push('/settings/logs'),
                  ),
                ],
              ),
            ),

            // 5. About
            const MuseCueSectionHeader("关于应用"),
            MuseCueCard(
              child: Column(
                children: [
                  ListTile(
                    key: const Key("SettingsScreen.SourceCode"),
                    leading: const MuseCueIconBadge(
                      icon: Icons.code_rounded,
                      color: MuseCueColors.accentSky,
                    ),
                    title: Text(
                      context.tr("HomeScreen.IconButton_SourceCode"),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: Colors.white.withAlpha(110),
                    ),
                    onTap: () => launchUrlFromString(kRepoUrl),
                  ),
                  const MuseCueCardDivider(),
                  FutureBuilder<PackageInfo>(
                    future: PackageInfo.fromPlatform(),
                    builder: (buildContext, packageInfo) => ListTile(
                      key: const Key("SettingsScreen.About"),
                      leading: const MuseCueIconBadge(
                        icon: Icons.info_rounded,
                        color: MuseCueColors.accentIndigo,
                      ),
                      title: Text(
                        context.tr("HomeScreen.IconButton_About"),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: packageInfo.hasData
                          ? Text(
                              "v${packageInfo.data!.version} (Build ${packageInfo.data!.buildNumber})",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : null,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: Colors.white.withAlpha(110),
                      ),
                      onTap: () => showAboutDialog(
                        context: context,
                        applicationName: context.tr("title"),
                        applicationIcon: Image.asset(
                          'assets/images/musecue_logo_transparent_white.png',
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
                                Text(
                                  context.tr("AboutDialog.Text_PrivacyText"),
                                ),
                                ElevatedButton(
                                  onPressed: () =>
                                      launchUrlFromString(kPrivacyPolicyUrl),
                                  child: MuseCueButtonLabel(
                                    context.tr(
                                      "AboutDialog.ElevatedButton_Privacy",
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Danger zone: Reset Settings
            MuseCueCard(
              borderColor: MuseCueColors.danger.withAlpha(70),
              child: ListTile(
                key: const Key("SettingsScreen.ListTile_Reset"),
                leading: const MuseCueIconBadge(
                  icon: Icons.restart_alt_rounded,
                  color: MuseCueColors.danger,
                ),
                title: Text(
                  context.tr("SettingsScreen.ListTile_Reset"),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFFCA5A5),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(context.tr("SettingsScreen.Reset_Warning")),
                      icon: const Icon(
                        Icons.warning_amber_rounded,
                        color: MuseCueColors.danger,
                        size: 28,
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: MuseCueButtonLabel(
                            context.tr("SettingsScreen.Abort"),
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: MuseCueColors.danger,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            ref.read(settingsProvider.notifier).resetSettings();
                            Navigator.pop(dialogContext);
                          },
                          child: MuseCueButtonLabel(
                            context.tr("SettingsScreen.Confirm"),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
