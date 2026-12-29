import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/models/script_model.drift.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/script_provider.dart';
import 'package:musecue/services/script_service.dart';
import 'package:musecue/ui/theme/musecue_design.dart';
import 'package:musecue/ui/widgets/prompter_live_settings_overlay.dart';

class ScriptEditorScreen extends ConsumerStatefulWidget {
  final ScriptModelData? initialScript;

  const ScriptEditorScreen({super.key, this.initialScript});

  @override
  ConsumerState<ScriptEditorScreen> createState() => _ScriptEditorScreenState();
}

class _ScriptEditorScreenState extends ConsumerState<ScriptEditorScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _textController;
  late final ScriptService _scriptService;
  Timer? _autoSaveTimer;
  Future<void> _saveQueue = Future.value();

  int? _scriptId;
  double? _scrollPosition;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;
  late String _fallbackEmptyTitle;

  @override
  void initState() {
    super.initState();
    _scriptService = ref.read(scriptServiceProvider.notifier);
    final initial = widget.initialScript;
    _scriptId = (initial != null && !initial.ephemeral) ? initial.id : null;
    _scrollPosition = initial?.scrollPosition;
    _titleController = TextEditingController(text: initial?.title ?? "");
    _textController = TextEditingController(text: initial?.scriptText ?? "");
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fallbackEmptyTitle = context.tr("empty_title");
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    if (_hasUnsavedChanges) {
      unawaited(_enqueuePersist(updateUi: false));
    }
    _titleController.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _onContentChanged() {
    setState(() {
      _hasUnsavedChanges = true;
      _isSaving = true;
    });

    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 550), () {
      _enqueuePersist(updateUi: true);
    });
  }

  Future<void> _enqueuePersist({required bool updateUi}) {
    _autoSaveTimer?.cancel();
    final titleSnapshot = _titleController.text;
    final textSnapshot = _textController.text;

    _saveQueue = _saveQueue.then(
      (_) => _doPersist(
        titleRaw: titleSnapshot,
        text: textSnapshot,
        updateUi: updateUi,
      ),
    );
    return _saveQueue;
  }

  Future<void> _doPersist({
    required String titleRaw,
    required String text,
    required bool updateUi,
  }) async {
    final trimmedTitle = titleRaw.trim();

    // Avoid saving an empty brand-new draft with no title and no content.
    if (_scriptId == null && trimmedTitle.isEmpty && text.trim().isEmpty) {
      _hasUnsavedChanges = false;
      if (updateUi && mounted) {
        setState(() => _isSaving = false);
      }
      return;
    }

    final effectiveTitle =
        trimmedTitle.isNotEmpty ? trimmedTitle : _fallbackEmptyTitle;

    final stateToSave = ScriptState(
      id: _scriptId,
      title: effectiveTitle,
      text: text,
      isSaved: true,
      scrollPosition: _scrollPosition,
      ephemeral: false,
    );

    if (_scriptId == null) {
      final newId = await _scriptService.saveAsNew(stateToSave);
      _scriptId = newId;
    } else {
      await _scriptService.save(stateToSave);
    }

    if (mounted) {
      final notifier = ref.read(scriptProvider.notifier);
      notifier.setId(_scriptId!);
      notifier.setTitle(effectiveTitle);
      notifier.setText(text);
      notifier.setEphemeral(false);
      notifier.setIsSaved(true);
    }

    _hasUnsavedChanges = false;
    if (updateUi && mounted) {
      setState(() => _isSaving = false);
    }
  }

  Future<void> _startTeleprompter() async {
    await _enqueuePersist(updateUi: true);
    if (!mounted) return;
    if (_scriptId != null) {
      final loaded = await _scriptService.loadScript(_scriptId!);
      ref.read(scriptProvider.notifier).loadScript(loaded);
    } else {
      final notifier = ref.read(scriptProvider.notifier);
      notifier.setTitle(_titleController.text.trim());
      notifier.setText(_textController.text);
    }
    if (!mounted) return;
    ref.invalidate(prompterProvider);
    ref.invalidate(liveSettingsVisibleProvider);
    await context.push("/teleprompter");
    if (PlatformCapabilities.isMobile) {
      await applyHomeOrientation();
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep scriptProvider alive while editing.
    ref.watch(scriptProvider);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _hasUnsavedChanges) {
          unawaited(_enqueuePersist(updateUi: false));
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF090B10),
        body: SafeArea(
          top: !PlatformCapabilities.isMacOS,
          child: Column(
            children: [
              const DesktopTitlebarStrip(),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  12,
                  PlatformCapabilities.isMacOS ? 4 : 10,
                  16,
                  10,
                ),
                child: Row(
                  children: [
                    _GlowCircleButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () async {
                        if (_hasUnsavedChanges) {
                          await _enqueuePersist(updateUi: false);
                        }
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isSaving
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF34D399),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      (_isSaving
                                              ? const Color(0xFF60A5FA)
                                              : const Color(0xFF34D399))
                                          .withAlpha(160),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isSaving
                                ? context.tr("HomeScreen.Saving")
                                : context.tr("HomeScreen.AutoSaved"),
                            style: TextStyle(
                              color: Colors.white.withAlpha(165),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: _startTeleprompter,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF6366F1), Color(0xFF3B82F6)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF4F46E5).withAlpha(110),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.tr("HomeScreen.ElevatedButton_Start"),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF151824), Color(0xFF0E111A)],
                      ),
                      border: Border.all(
                        color: Colors.white.withAlpha(22),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF4F46E5).withAlpha(28),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: Column(
                      children: [
                        TextField(
                          controller: _titleController,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: InputDecoration(
                            hintText: context.tr(
                              "HomeScreen.TitleField_hintText",
                            ),
                            hintStyle: TextStyle(
                              color: Colors.white.withAlpha(80),
                              fontWeight: FontWeight.w600,
                            ),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                          onChanged: (_) => _onContentChanged(),
                        ),
                        Divider(color: Colors.white.withAlpha(20), height: 20),
                        Expanded(
                          child: TextField(
                            controller: _textController,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            keyboardType: TextInputType.multiline,
                            style: TextStyle(
                              color: Colors.white.withAlpha(230),
                              fontSize: 16,
                              height: 1.65,
                            ),
                            decoration: InputDecoration(
                              hintText: context.tr(
                                "HomeScreen.TextField_hintText",
                              ),
                              hintStyle: TextStyle(
                                color: Colors.white.withAlpha(70),
                              ),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                            onChanged: (_) => _onContentChanged(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlowCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _GlowCircleButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF171B26),
            border: Border.all(color: Colors.white.withAlpha(24)),
          ),
          child: Icon(icon, color: Colors.white.withAlpha(230), size: 20),
        ),
      ),
    );
  }
}
