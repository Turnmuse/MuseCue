import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/script_provider.dart';
import 'package:musecue/services/script_service.dart';
import 'package:musecue/ui/screens/script_editor_screen.dart';
import 'package:musecue/ui/theme/musecue_design.dart';
import 'package:musecue/ui/widgets/background_download_banner.dart';
import 'package:musecue/ui/widgets/prompter_live_settings_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kHomeDesktopViewModeKey = 'home_desktop_view_mode';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";
  bool _isGridView = false;

  @override
  void initState() {
    super.initState();
    applyHomeOrientation();
    if (PlatformCapabilities.isDesktop) {
      SharedPreferences.getInstance().then((prefs) {
        final mode = prefs.getString(_kHomeDesktopViewModeKey);
        if (mounted && mode != null) {
          setState(() => _isGridView = mode == 'grid');
        }
      });
    }

    LicenseRegistry.addLicense(() async* {
      final openDyslexicLicense = await rootBundle.loadString(
        'assets/licenses/openDyslexicLicense.txt',
      );
      yield LicenseEntryWithLineBreaks(['OpenDyslexic'], openDyslexicLicense);
      final exoLicense = await rootBundle.loadString(
        'assets/licenses/exoLicense.txt',
      );
      yield LicenseEntryWithLineBreaks(['Exo'], exoLicense);
      final robotoLicense = await rootBundle.loadString(
        'assets/licenses/robotoLicense.txt',
      );
      yield LicenseEntryWithLineBreaks(['roboto'], robotoLicense);
      final robotoMonoLicense = await rootBundle.loadString(
        'assets/licenses/robotoMonoLicense.txt',
      );
      yield LicenseEntryWithLineBreaks(['roboto mono'], robotoMonoLicense);
      final robotoSlabLicense = await rootBundle.loadString(
        'assets/licenses/robotoSlabLicense.txt',
      );
      yield LicenseEntryWithLineBreaks(['roboto slab'], robotoSlabLicense);
    });

    // Startup popups disabled for MuseCue.
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _setDesktopViewMode(bool isGrid) async {
    setState(() => _isGridView = isGrid);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kHomeDesktopViewModeKey, isGrid ? 'grid' : 'list');
  }

  Future<void> _openEditorForNewScript() async {
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ScriptEditorScreen()));
  }

  Future<void> _openEditorForScript(ScriptDisplayData item) async {
    final scriptService = ref.read(scriptServiceProvider.notifier);
    final loaded = await scriptService.loadScript(item.id);
    ref.read(scriptProvider.notifier).loadScript(loaded);

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScriptEditorScreen(initialScript: loaded),
      ),
    );
  }

  Future<void> _startPrompterForScript(ScriptDisplayData item) async {
    final scriptService = ref.read(scriptServiceProvider.notifier);
    final loaded = await scriptService.loadScript(item.id);
    ref.read(scriptProvider.notifier).loadScript(loaded);
    ref.invalidate(prompterProvider);
    ref.invalidate(liveSettingsVisibleProvider);

    if (!mounted) return;
    await context.push("/teleprompter");
    if (PlatformCapabilities.isMobile) {
      await applyHomeOrientation();
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    }
  }

  Future<void> _importScriptFromFile() async {
    final result = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['txt', 'md'],
    );
    if (result == null || result.path == null) return;

    final fileContent = await File(result.path!).readAsString();
    final scriptService = ref.read(scriptServiceProvider.notifier);
    final newScriptId = await scriptService.saveAsNew(
      ScriptState(
        id: null,
        text: fileContent,
        title: result.name,
        isSaved: true,
        scrollPosition: null,
        ephemeral: false,
      ),
    );
    final newScript = await scriptService.loadScript(newScriptId);
    ref.read(scriptProvider.notifier).loadScript(newScript);

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScriptEditorScreen(initialScript: newScript),
      ),
    );
  }

  Future<void> _confirmDeleteScript(ScriptDisplayData item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF151824),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withAlpha(24)),
        ),
        title: Text(
          context.tr("HomeScreen.DeleteConfirmTitle"),
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          context.tr("HomeScreen.DeleteConfirmBody", args: [item.title]),
          style: TextStyle(color: Colors.white.withAlpha(190)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              context.tr("HomeScreen.DiscardConfirmDialog.Cancel"),
              style: TextStyle(color: Colors.white.withAlpha(180)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.tr("SettingsScreen.Confirm")),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(scriptServiceProvider.notifier).deleteScript(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scriptsStream = ref.watch(scriptServiceProvider.notifier).getScripts();

    return Scaffold(
      backgroundColor: const Color(0xFF090B10),
      body: Stack(
        children: [
          // Subtle ambient glow at top of canvas (Attachment 1 dark glow aesthetic)
          Positioned(
            top: -120,
            right: -80,
            child: IgnorePointer(
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF6366F1).withAlpha(55),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -90,
            child: IgnorePointer(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF0EA5E9).withAlpha(40),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: StreamBuilder<List<ScriptDisplayData>>(
              stream: scriptsStream,
              builder: (context, snapshot) {
                final allScripts = snapshot.data ?? const <ScriptDisplayData>[];
                final query = _searchQuery.trim().toLowerCase();
                final filtered = query.isEmpty
                    ? allScripts
                    : allScripts
                          .where(
                            (s) =>
                                s.title.toLowerCase().contains(query) ||
                                s.preview.toLowerCase().contains(query),
                          )
                          .toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const DesktopTitlebarStrip(),
                    // Header (Attachment 2 clean top bar: title left, circular action buttons right)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        PlatformCapabilities.isMacOS ? 6 : 16,
                        20,
                        12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Image.asset(
                                  'assets/images/musecue_logo_transparent_white.png',
                                  width: 46,
                                  height: 46,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "MuseCue",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      context.tr(
                                        "HomeScreen.ScriptCount",
                                        args: [allScripts.length.toString()],
                                      ),
                                      style: TextStyle(
                                        color: Colors.white.withAlpha(120),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          _HeaderActionCircle(
                            icon: Icons.add_rounded,
                            tooltip: context.tr("HomeScreen.NewScript"),
                            highlighted: true,
                            onTap: _openEditorForNewScript,
                          ),
                          const SizedBox(width: 10),
                          _HeaderActionCircle(
                            icon: Icons.file_open_outlined,
                            tooltip: context.tr("HomeScreen.ImportFile"),
                            onTap: _importScriptFromFile,
                          ),
                          const SizedBox(width: 10),
                          _HeaderActionCircle(
                            key: const Key("HomeScreen.IconButton_Settings"),
                            icon: Icons.settings_outlined,
                            tooltip: context.tr(
                              "HomeScreen.IconButton_Settings",
                            ),
                            onTap: () => context.push("/settings"),
                          ),
                        ],
                      ),
                    ),
                    // Search Pill + Desktop List/Grid View Toggle
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  MuseCueMetrics.inputRadius,
                                ),
                                color: const Color(0xFF141824),
                                border: Border.all(
                                  color: Colors.white.withAlpha(20),
                                ),
                              ),
                              child: TextField(
                                controller: _searchController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                onChanged: (v) =>
                                    setState(() => _searchQuery = v),
                                decoration: InputDecoration(
                                  prefixIcon: Icon(
                                    Icons.search_rounded,
                                    color: Colors.white.withAlpha(120),
                                    size: 20,
                                  ),
                                  suffixIcon: _searchQuery.isNotEmpty
                                      ? IconButton(
                                          icon: Icon(
                                            Icons.close_rounded,
                                            color: Colors.white.withAlpha(120),
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            _searchController.clear();
                                            setState(() => _searchQuery = "");
                                          },
                                        )
                                      : null,
                                  hintText: context.tr("HomeScreen.SearchHint"),
                                  hintStyle: TextStyle(
                                    color: Colors.white.withAlpha(95),
                                    fontSize: 14,
                                  ),
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (PlatformCapabilities.isDesktop) ...[
                            const SizedBox(width: 10),
                            Container(
                              height: 44,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF141824),
                                borderRadius: BorderRadius.circular(
                                  MuseCueMetrics.inputRadius,
                                ),
                                border: Border.all(
                                  color: Colors.white.withAlpha(20),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _ViewToggleButton(
                                    icon: Icons.view_list_rounded,
                                    tooltip: '列表视图',
                                    selected: !_isGridView,
                                    onTap: () => _setDesktopViewMode(false),
                                  ),
                                  const SizedBox(width: 2),
                                  _ViewToggleButton(
                                    icon: Icons.grid_view_rounded,
                                    tooltip: '宫格视图',
                                    selected: _isGridView,
                                    onTap: () => _setDesktopViewMode(true),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const BackgroundModelDownloadBanner(
                      margin: EdgeInsets.fromLTRB(20, 0, 20, 12),
                    ),
                    // Script Cards List (desktop supports toggle between single-row list & grid)
                    Expanded(
                      child: filtered.isEmpty
                          ? _EmptyScriptsView(
                              isSearching: query.isNotEmpty,
                              onCreateNew: _openEditorForNewScript,
                              onImport: _importScriptFromFile,
                            )
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final isDesktop =
                                    PlatformCapabilities.isDesktop;
                                if (isDesktop && !_isGridView) {
                                  return ListView.separated(
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      0,
                                      20,
                                      24,
                                    ),
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 8),
                                    itemBuilder: (context, index) {
                                      final item = filtered[index];
                                      return _DesktopScriptListRow(
                                        item: item,
                                        onTap: () => _openEditorForScript(item),
                                        onStartPrompter: () =>
                                            _startPrompterForScript(item),
                                        onDelete: () =>
                                            _confirmDeleteScript(item),
                                      );
                                    },
                                  );
                                }
                                final useGrid =
                                    isDesktop &&
                                    _isGridView &&
                                    constraints.maxWidth >= 720;
                                if (useGrid) {
                                  final cols =
                                      constraints.maxWidth >= 1120 ? 3 : 2;
                                  return GridView.builder(
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      0,
                                      20,
                                      24,
                                    ),
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: cols,
                                      mainAxisSpacing: 12,
                                      crossAxisSpacing: 12,
                                      mainAxisExtent: 162,
                                    ),
                                    itemCount: filtered.length,
                                    itemBuilder: (context, index) {
                                      final item = filtered[index];
                                      return _ScriptGlowCard(
                                        item: item,
                                        accentIndex: index,
                                        onTap: () => _openEditorForScript(item),
                                        onStartPrompter: () =>
                                            _startPrompterForScript(item),
                                        onDelete: () =>
                                            _confirmDeleteScript(item),
                                      );
                                    },
                                  );
                                }
                                return ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    0,
                                    20,
                                    28,
                                  ),
                                  itemCount: filtered.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 14),
                                  itemBuilder: (context, index) {
                                    final item = filtered[index];
                                    return _ScriptGlowCard(
                                      item: item,
                                      accentIndex: index,
                                      onTap: () => _openEditorForScript(item),
                                      onStartPrompter: () =>
                                          _startPrompterForScript(item),
                                      onDelete: () =>
                                          _confirmDeleteScript(item),
                                    );
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewToggleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  const _ViewToggleButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: selected
            ? MuseCueColors.accentIndigo.withAlpha(190)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 36,
            child: Icon(
              icon,
              size: 18,
              color: selected ? Colors.white : Colors.white.withAlpha(140),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopScriptListRow extends StatelessWidget {
  final ScriptDisplayData item;
  final VoidCallback onTap;
  final VoidCallback onStartPrompter;
  final VoidCallback onDelete;

  const _DesktopScriptListRow({
    required this.item,
    required this.onTap,
    required this.onStartPrompter,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat(
      'MM-dd HH:mm',
    ).format(item.createdAt.toLocal());
    final previewText = item.preview.isEmpty
        ? context.tr("HomeScreen.EmptyPreview")
        : item.preview.replaceAll(RegExp(r'\s+'), ' ').trim();

    return Material(
      color: const Color(0xFF131622),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MuseCueMetrics.cardRadius),
        side: BorderSide(color: Colors.white.withAlpha(20)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withAlpha(10),
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Tooltip(
                  message: context.tr("HomeScreen.ElevatedButton_Start"),
                  child: Material(
                    color: MuseCueColors.accentIndigo.withAlpha(210),
                    borderRadius: BorderRadius.circular(8),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onStartPrompter,
                      child: const SizedBox(
                        width: 30,
                        height: 30,
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  flex: 2,
                  fit: FlexFit.tight,
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Text(
                    previewText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withAlpha(
                        item.preview.isEmpty ? 75 : 130,
                      ),
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  formattedDate,
                  style: TextStyle(
                    color: Colors.white.withAlpha(110),
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: '编辑',
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: Colors.white.withAlpha(155),
                  ),
                  onPressed: onTap,
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: context.tr("OpenFileScreen.ListTile_Delete"),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 17,
                    color: Color(0xFFF87171),
                  ),
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderActionCircle extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool highlighted;

  const _HeaderActionCircle({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: highlighted
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF7C3AED), Color(0xFF3B82F6)],
                    )
                  : null,
              color: highlighted ? null : const Color(0xFF161A26),
              border: Border.all(
                color: highlighted
                    ? Colors.white.withAlpha(60)
                    : Colors.white.withAlpha(24),
              ),
              boxShadow: highlighted
                  ? [
                      BoxShadow(
                        color: const Color(0xFF6366F1).withAlpha(110),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              icon,
              color: Colors.white.withAlpha(highlighted ? 255 : 220),
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}

class _ScriptGlowCard extends StatelessWidget {
  final ScriptDisplayData item;
  final int accentIndex;
  final VoidCallback onTap;
  final VoidCallback onStartPrompter;
  final VoidCallback onDelete;

  const _ScriptGlowCard({
    required this.item,
    required this.accentIndex,
    required this.onTap,
    required this.onStartPrompter,
    required this.onDelete,
  });

  static const _glowPalettes = [
    (Color(0xFF6366F1), Color(0xFF38BDF8)), // Indigo -> Cyan
    (Color(0xFFA855F7), Color(0xFF6366F1)), // Purple -> Indigo
    (Color(0xFF3B82F6), Color(0xFF2DD4BF)), // Blue -> Teal
  ];

  @override
  Widget build(BuildContext context) {
    final (glowA, glowB) = _glowPalettes[accentIndex % _glowPalettes.length];
    final formattedDate = DateFormat(
      'yyyy-MM-dd HH:mm',
    ).format(item.createdAt.toLocal());
    final previewText = item.preview.isEmpty
        ? context.tr("HomeScreen.EmptyPreview")
        : item.preview;

    final cardRadius = MuseCueMetrics.homeCardRadius;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(color: Colors.white.withAlpha(24), width: 1),
        boxShadow: [
          BoxShadow(
            color: glowA.withAlpha(PlatformCapabilities.isDesktop ? 18 : 32),
            blurRadius: PlatformCapabilities.isDesktop ? 14 : 24,
            offset: Offset(0, PlatformCapabilities.isDesktop ? 4 : 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(cardRadius - 1),
        child: Material(
          color: const Color(0xFF131622),
          child: InkWell(
            onTap: onTap,
            splashColor: glowA.withAlpha(35),
            highlightColor: Colors.white.withAlpha(10),
            child: Stack(
              children: [
                // Dark luminous glow sweep at bottom-right (Attachment 1 signature look)
                Positioned(
                  right: -36,
                  bottom: -46,
                  child: IgnorePointer(
                    child: Container(
                      width: 190,
                      height: 120,
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            glowB.withAlpha(95),
                            glowA.withAlpha(45),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top section: Title + Start Teleprompter luminous icon button
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    height: 1.3,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: 13,
                                      color: Colors.white.withAlpha(115),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      formattedDate,
                                      style: TextStyle(
                                        color: Colors.white.withAlpha(125),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Tooltip(
                            message: context.tr(
                              "HomeScreen.ElevatedButton_Start",
                            ),
                            child: GestureDetector(
                              onTap: onStartPrompter,
                              child: Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [glowA, glowB],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: glowA.withAlpha(115),
                                      blurRadius: 16,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(color: Colors.white.withAlpha(20), height: 1),
                      const SizedBox(height: 12),
                      // Bottom section: Content preview + Delete icon button
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text(
                              previewText,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withAlpha(
                                  item.preview.isEmpty ? 85 : 175,
                                ),
                                fontSize: 13.5,
                                height: 1.45,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Tooltip(
                            message: context.tr(
                              "OpenFileScreen.ListTile_Delete",
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: onDelete,
                                borderRadius: BorderRadius.circular(12),
                                splashColor: const Color(
                                  0xFFEF4444,
                                ).withAlpha(70),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    color: const Color(
                                      0xFFEF4444,
                                    ).withAlpha(42),
                                    border: Border.all(
                                      color: const Color(
                                        0xFFEF4444,
                                      ).withAlpha(115),
                                      width: 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(
                                          0xFFEF4444,
                                        ).withAlpha(45),
                                        blurRadius: 10,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Color(0xFFF87171),
                                    size: 19,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyScriptsView extends StatelessWidget {
  final bool isSearching;
  final VoidCallback onCreateNew;
  final VoidCallback onImport;

  const _EmptyScriptsView({
    required this.isSearching,
    required this.onCreateNew,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF171B2A), Color(0xFF10131D)],
            ),
            border: Border.all(color: Colors.white.withAlpha(22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSearching
                    ? Icons.search_off_rounded
                    : Icons.description_outlined,
                color: const Color(0xFF818CF8),
                size: 44,
              ),
              const SizedBox(height: 14),
              Text(
                context.tr("OpenFileScreen.if_empty"),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withAlpha(200),
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              if (!isSearching) ...[
                const SizedBox(height: 20),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6366F1),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: onCreateNew,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(context.tr("HomeScreen.NewScript")),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white.withAlpha(220),
                        side: BorderSide(color: Colors.white.withAlpha(45)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: onImport,
                      icon: const Icon(Icons.file_open_outlined, size: 18),
                      label: Text(context.tr("HomeScreen.ImportFile")),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
