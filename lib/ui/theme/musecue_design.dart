import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';

/// Returns true on phone-sized Android/iOS handsets (shortest logical side < 600dp).
/// Tablets and desktop platforms return false so they retain free rotation.
bool isPhoneHandset() {
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return false;
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) return true;
  final view = views.first;
  final logicalSize = view.physicalSize / view.devicePixelRatio;
  return logicalSize.shortestSide < 600;
}

/// Applies the standard non-prompter orientation: locked portrait on phones,
/// free orientation on tablets/desktops.
Future<void> applyHomeOrientation() async {
  if (isPhoneHandset()) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  } else {
    await SystemChrome.setPreferredOrientations([]);
  }
}

/// Shared dark-luminous visual design tokens matching MuseCue's HomeScreen.
abstract final class MuseCueColors {
  static const Color canvas = Color(0xFF090B10);
  static const Color panel = Color(0xEE0D101A);
  static const Color card = Color(0xFF121622);
  static const Color cardElevated = Color(0xFF171C2C);
  static const Color accentIndigo = Color(0xFF6366F1);
  static const Color accentSky = Color(0xFF0EA5E9);
  static const Color accentViolet = Color(0xFF8B5CF6);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);

  static Color borderSubtle = Colors.white.withAlpha(20);
  static Color borderPanel = Colors.white.withAlpha(26);
  static Color textPrimary = Colors.white.withAlpha(242);
  static Color textSecondary = Colors.white.withAlpha(145);
  static Color textMuted = Colors.white.withAlpha(105);
}

/// Adaptive border radii & spacing tokens: crisp desktop geometry on
/// macOS/Windows while preserving rounded mobile aesthetics on Android/iOS.
abstract final class MuseCueMetrics {
  static double get cardRadius => PlatformCapabilities.isDesktop ? 10.0 : 18.0;
  static double get homeCardRadius =>
      PlatformCapabilities.isDesktop ? 12.0 : 24.0;
  static double get inputRadius => PlatformCapabilities.isDesktop ? 8.0 : 18.0;
  static double get buttonRadius => PlatformCapabilities.isDesktop ? 8.0 : 12.0;
  static double get dialogRadius =>
      PlatformCapabilities.isDesktop ? 12.0 : 20.0;
  static double get iconBadgeRadius =>
      PlatformCapabilities.isDesktop ? 7.0 : 10.0;
}

/// Slim draggable dark titlebar strip rendered on macOS normal windows so the
/// native traffic lights blend seamlessly into MuseCue's dark UI without
/// overlapping back buttons or page titles.
class DesktopTitlebarStrip extends ConsumerWidget {
  final Color? backgroundColor;

  const DesktopTitlebarStrip({super.key, this.backgroundColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!PlatformCapabilities.isMacOS) return const SizedBox.shrink();
    final win = ref.watch(desktopWindowProvider);
    if (win.isInPrompterView && win.mode.name != 'normal') {
      return const SizedBox.shrink();
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) =>
          ref.read(desktopWindowProvider.notifier).startWindowDrag(),
      child: Container(
        height: 28,
        width: double.infinity,
        color: backgroundColor ?? Colors.transparent,
      ),
    );
  }
}

/// Unified dark theme scoped to Settings, Model Manager, and Live Settings Panel.
ThemeData buildMuseCueDarkTheme(BuildContext context) {
  final isDesktop = PlatformCapabilities.isDesktop;
  final base = ThemeData.dark(useMaterial3: true);
  final scheme = ColorScheme.dark(
    primary: MuseCueColors.accentIndigo,
    onPrimary: Colors.white,
    secondary: MuseCueColors.accentSky,
    onSecondary: Colors.white,
    surface: MuseCueColors.card,
    onSurface: MuseCueColors.textPrimary,
    error: MuseCueColors.danger,
    onError: Colors.white,
    outline: Colors.white.withAlpha(42),
    outlineVariant: Colors.white.withAlpha(20),
  );

  return base.copyWith(
    colorScheme: scheme,
    visualDensity:
        isDesktop ? VisualDensity.compact : VisualDensity.standard,
    scaffoldBackgroundColor: MuseCueColors.canvas,
    canvasColor: MuseCueColors.card,
    cardColor: MuseCueColors.card,
    dividerColor: Colors.white.withAlpha(18),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: Colors.white,
      centerTitle: false,
      toolbarHeight: isDesktop ? 44 : 56,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: isDesktop ? 15.5 : 18,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
      iconTheme: IconThemeData(color: Colors.white, size: isDesktop ? 19 : 22),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: Colors.white.withAlpha(200),
      textColor: MuseCueColors.textPrimary,
      titleTextStyle: TextStyle(
        color: MuseCueColors.textPrimary,
        fontSize: isDesktop ? 13.5 : 14.5,
        fontWeight: FontWeight.w500,
      ),
      subtitleTextStyle: TextStyle(
        color: MuseCueColors.textSecondary,
        fontSize: isDesktop ? 11.5 : 12,
        height: 1.35,
      ),
      contentPadding: isDesktop
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 1)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      minVerticalPadding: isDesktop ? 4 : 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MuseCueMetrics.cardRadius),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return Colors.white.withAlpha(70);
        }
        return Colors.white;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return MuseCueColors.accentIndigo;
        }
        return Colors.white.withAlpha(32);
      }),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: MuseCueColors.accentIndigo,
      inactiveTrackColor: Colors.white.withAlpha(28),
      thumbColor: Colors.white,
      overlayColor: MuseCueColors.accentIndigo.withAlpha(45),
      trackHeight: isDesktop ? 3.0 : 3.5,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: isDesktop ? 6.5 : 7.5),
      overlayShape: RoundSliderOverlayShape(overlayRadius: isDesktop ? 13 : 15),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF141826),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MuseCueMetrics.dialogRadius),
        side: BorderSide(color: Colors.white.withAlpha(24)),
      ),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: isDesktop ? 15.5 : 17,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: TextStyle(
        color: Colors.white.withAlpha(190),
        fontSize: isDesktop ? 13 : 14,
        height: 1.45,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: MuseCueColors.accentIndigo,
        foregroundColor: Colors.white,
        elevation: 0,
        textStyle: TextStyle(
          fontSize: isDesktop ? 13 : 13.5,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MuseCueMetrics.buttonRadius),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: BorderSide(color: Colors.white.withAlpha(36)),
        textStyle: TextStyle(
          fontSize: isDesktop ? 12.5 : 13,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MuseCueMetrics.buttonRadius),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white.withAlpha(200),
        textStyle: TextStyle(
          fontSize: isDesktop ? 13 : 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: MuseCueColors.cardElevated,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MuseCueMetrics.inputRadius),
        borderSide: BorderSide(color: Colors.white.withAlpha(26)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MuseCueMetrics.inputRadius),
        borderSide: BorderSide(color: Colors.white.withAlpha(24)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MuseCueMetrics.inputRadius),
        borderSide: const BorderSide(
          color: MuseCueColors.accentIndigo,
          width: 1.4,
        ),
      ),
    ),
  );
}

/// Full-page scaffold with ambient dark glow and clean rounded header.
class MuseCuePageScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  const MuseCuePageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final isDesktop = PlatformCapabilities.isDesktop;
    final contentBody = isDesktop
        ? Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: body,
            ),
          )
        : body;

    return Theme(
      data: buildMuseCueDarkTheme(context),
      child: Scaffold(
        backgroundColor: MuseCueColors.canvas,
        extendBodyBehindAppBar: false,
        floatingActionButton: floatingActionButton,
        body: Stack(
          children: [
            Positioned(
              top: -130,
              right: -90,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        MuseCueColors.accentIndigo.withAlpha(42),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Column(
              children: [
                const DesktopTitlebarStrip(),
                SafeArea(
                  bottom: false,
                  top: !PlatformCapabilities.isMacOS,
                  child: SizedBox(
                    height: isDesktop ? 44 : 56,
                    child: Row(
                      children: [
                        if (Navigator.of(context).canPop())
                          IconButton(
                            icon: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: isDesktop ? 16 : 19,
                              color: Colors.white,
                            ),
                            onPressed: () => Navigator.of(context).maybePop(),
                          )
                        else
                          const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isDesktop ? 15.5 : 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        ...?actions,
                        const SizedBox(width: 6),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: SafeArea(top: false, child: contentBody),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Grouped dark luminous card container.
class MuseCueCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;

  const MuseCueCard({
    super.key,
    required this.child,
    this.padding,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MuseCueColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MuseCueMetrics.cardRadius),
        side: BorderSide(
          color: borderColor ?? MuseCueColors.borderSubtle,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );
  }
}

/// Section header placed above a MuseCueCard.
class MuseCueSectionHeader extends StatelessWidget {
  final String title;
  final EdgeInsetsGeometry padding;

  const MuseCueSectionHeader(
    this.title, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(6, 16, 6, 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: MuseCueColors.textSecondary,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

/// Subtle hairline divider inside a MuseCueCard.
class MuseCueCardDivider extends StatelessWidget {
  const MuseCueCardDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 14,
      endIndent: 14,
      color: Colors.white.withAlpha(14),
    );
  }
}

/// Soft-tinted rounded icon container used in settings rows & cards.
class MuseCueIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;

  const MuseCueIconBadge({
    super.key,
    required this.icon,
    this.color = MuseCueColors.accentIndigo,
    this.size = 34,
    this.iconSize = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withAlpha(34),
        borderRadius: BorderRadius.circular(MuseCueMetrics.iconBadgeRadius),
        border: Border.all(color: color.withAlpha(65), width: 0.8),
      ),
      child: Icon(icon, color: color, size: iconSize),
    );
  }
}

/// Single-line button label that scales down slightly instead of wrapping.
class MuseCueButtonLabel extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const MuseCueButtonLabel(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        style: style,
      ),
    );
  }
}
