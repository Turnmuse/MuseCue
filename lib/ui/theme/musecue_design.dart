import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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

/// Unified dark theme scoped to Settings, Model Manager, and Live Settings Panel.
ThemeData buildMuseCueDarkTheme(BuildContext context) {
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
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
      iconTheme: const IconThemeData(color: Colors.white, size: 22),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: Colors.white.withAlpha(200),
      textColor: MuseCueColors.textPrimary,
      titleTextStyle: TextStyle(
        color: MuseCueColors.textPrimary,
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
      ),
      subtitleTextStyle: TextStyle(
        color: MuseCueColors.textSecondary,
        fontSize: 12,
        height: 1.35,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      minVerticalPadding: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
      trackHeight: 3.5,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.5),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF141826),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withAlpha(24)),
      ),
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: TextStyle(
        color: Colors.white.withAlpha(190),
        fontSize: 14,
        height: 1.45,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: MuseCueColors.accentIndigo,
        foregroundColor: Colors.white,
        elevation: 0,
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: BorderSide(color: Colors.white.withAlpha(36)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white.withAlpha(200),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: MuseCueColors.cardElevated,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withAlpha(26)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withAlpha(24)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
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
    return Theme(
      data: buildMuseCueDarkTheme(context),
      child: Scaffold(
        backgroundColor: MuseCueColors.canvas,
        extendBodyBehindAppBar: false,
        appBar: AppBar(
          leading: Navigator.of(context).canPop()
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
                  onPressed: () => Navigator.of(context).maybePop(),
                )
              : null,
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: actions,
        ),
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
            SafeArea(top: false, child: body),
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
    return Container(
      decoration: BoxDecoration(
        color: MuseCueColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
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
        borderRadius: BorderRadius.circular(10),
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
