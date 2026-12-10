import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/core/disabled_feature_screen_state.dart';
import 'package:musecue/models/keybinding.dart';
import 'package:musecue/providers/feature_provider.dart';
import 'package:musecue/providers/keybinding_provider.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

abstract class AppSetting extends ConsumerWidget {
  final Feature feature;
  final String displayText;
  final bool enabled;

  const AppSetting({
    super.key,
    required this.feature,
    required this.displayText,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!_isEnabled(ref)) {
      return FeatureDisabledAppSetting(
        displayText: displayText,
        feature: feature,
      );
    }

    return buildSetting(context, ref);
  }

  bool _isEnabled(WidgetRef ref) {
    return ref.watch(
      featuresProvider.select((s) => s.features.contains(feature)),
    );
  }

  Widget buildSetting(BuildContext context, WidgetRef ref);
}

abstract class StatefulAppSetting extends ConsumerStatefulWidget {
  final Feature feature;
  final String displayText;
  final bool enabled;

  const StatefulAppSetting({
    super.key,
    required this.feature,
    required this.displayText,
    this.enabled = true,
  });
}

abstract class StatefulAppSettingState<T extends StatefulAppSetting>
    extends ConsumerState<T> {
  @override
  Widget build(BuildContext context) {
    if (!_isEnabled()) {
      return FeatureDisabledAppSetting(
        displayText: widget.displayText,
        feature: widget.feature,
      );
    }

    return buildSetting(context);
  }

  bool _isEnabled() {
    return ref.watch(
      featuresProvider.select((s) => s.features.contains(widget.feature)),
    );
  }

  Widget buildSetting(BuildContext context);
}

class FeatureDisabledAppSetting extends ConsumerWidget {
  final String displayText;
  final Feature feature;

  const FeatureDisabledAppSetting({
    super.key,
    required this.displayText,
    required this.feature,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      tileColor: Colors.blueGrey.withAlpha(30),
      title: Text(displayText),
      subtitle: Text(context.tr("ProFeatureDisabled")),
      onTap: () => context.push(
        "/disabledfeature",
        extra: DisabledFeatureScreenRouterExtra(feature: feature),
      ),
    );
  }
}

class DropdownAppSetting<T> extends AppSetting {
  final T value;
  final Function(T) onValueChanged;
  final List<(String, T)> values;
  final Widget Function(T)? valueDisplayBuilder;

  const DropdownAppSetting({
    super.key,
    required super.feature,
    required super.displayText,
    super.enabled,
    required this.value,
    required this.onValueChanged,
    required this.values,
    this.valueDisplayBuilder,
  });

  @override
  Widget buildSetting(BuildContext context, WidgetRef ref) {
    return ListTile(
      title: Text(
        displayText,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: enabled ? MuseCueColors.textPrimary : MuseCueColors.textMuted,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      enabled: enabled,
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 168),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            color: MuseCueColors.cardElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withAlpha(24)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              isExpanded: true,
              isDense: true,
              elevation: 4,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: Colors.white.withAlpha(180),
              ),
              dropdownColor: const Color(0xFF171C2C),
              borderRadius: BorderRadius.circular(12),
              style: TextStyle(
                color: MuseCueColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              value: value,
              items: values.map((item) {
                return DropdownMenuItem<T>(
                  value: item.$2,
                  child: valueDisplayBuilder != null
                      ? valueDisplayBuilder!(item.$2)
                      : Text(
                          item.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                );
              }).toList(),
              onChanged: enabled
                  ? (newValue) {
                      if (newValue != null) onValueChanged(newValue);
                    }
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class BooleanAppSetting extends AppSetting {
  final bool value;
  final Function(bool) onValueChanged;

  const BooleanAppSetting({
    super.key,
    required super.feature,
    required super.displayText,
    super.enabled,
    required this.value,
    required this.onValueChanged,
  });

  @override
  Widget buildSetting(BuildContext context, WidgetRef ref) {
    return ListTile(
      title: Text(
        displayText,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: enabled ? MuseCueColors.textPrimary : MuseCueColors.textMuted,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      enabled: enabled,
      trailing: Switch(
        value: value,
        onChanged: enabled ? onValueChanged : null,
      ),
      onTap: enabled ? () => onValueChanged(!value) : null,
    );
  }
}

class LinkAppSetting extends AppSetting {
  const LinkAppSetting({
    super.key,
    required super.displayText,
    required super.feature,
    super.enabled,
    required this.value,
    this.leadingIcon,
    this.leadingColor,
    this.subtitle,
  });

  final String value;
  final IconData? leadingIcon;
  final Color? leadingColor;
  final String? subtitle;

  @override
  Widget buildSetting(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: leadingIcon != null
          ? MuseCueIconBadge(
              icon: leadingIcon!,
              color: leadingColor ?? MuseCueColors.accentIndigo,
            )
          : null,
      title: Text(
        displayText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: enabled ? MuseCueColors.textPrimary : MuseCueColors.textMuted,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      trailing: Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: Colors.white.withAlpha(110),
      ),
      enabled: enabled,
      onTap: enabled ? () => context.push(value) : null,
    );
  }
}

class KeybindingAppSetting extends StatefulAppSetting {
  const KeybindingAppSetting({
    super.key,
    required super.feature,
    required super.displayText,
    super.enabled,
    required this.bindings,
    required this.bindingAction,
  });

  final List<Keybinding> bindings;
  final CommandAction bindingAction;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _KeybindingAppSettingState();
}

class _KeybindingAppSettingState
    extends StatefulAppSettingState<KeybindingAppSetting> {
  @override
  Widget buildSetting(BuildContext context) {
    return ListTile(
      title: Text(widget.displayText),
      enabled: widget.enabled,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _getBindingsDisplay(),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: Colors.white.withAlpha(110),
          ),
        ],
      ),
      onTap: widget.enabled ? () => _showDialog(context) : null,
    );
  }

  void _showDialog(BuildContext context) {
    final List<Keybinding> dialogBindings = List<Keybinding>.from(
      widget.bindings,
    );

    final keybindingNotifier = ref.read(keybindingsProvider.notifier);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(
            context.tr("SettingsScreen.KeybindingsSettings.ChangeBindings"),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              children: [
                ...dialogBindings.map(
                  (b) => ListTile(
                    title: Text(_getBindingDisplay(b)),
                    trailing: IconButton(
                      onPressed: () {
                        keybindingNotifier.removeBinding(
                          widget.bindingAction,
                          b,
                        );
                        setState(() {
                          dialogBindings.remove(b);
                        });
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    ),
                  ),
                ),
                ListTile(
                  key: const Key("KeybindingAppSetting.ListTile_AddBinding"),
                  title: Text(
                    context.tr("SettingsScreen.KeybindingsSettings.AddBinding"),
                  ),
                  onTap: () async {
                    final newBinding = await _captureBinding(context);
                    if (newBinding == null) {
                      return;
                    }
                    if (dialogBindings.any(
                      (existing) => _isSameBinding(existing, newBinding),
                    )) {
                      return;
                    }
                    keybindingNotifier.addBinding(
                      widget.bindingAction,
                      newBinding,
                    );
                    setState(() {
                      dialogBindings.add(newBinding);
                    });
                  },
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text(context.tr("SettingsScreen.ElevatedButton_Save")),
            ),
          ],
        ),
      ),
    );
  }

  Future<Keybinding?> _captureBinding(BuildContext context) async {
    final focusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (focusNode.canRequestFocus) {
        focusNode.requestFocus();
      }
    });

    final binding = await showDialog<Keybinding>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          context.tr("SettingsScreen.KeybindingsSettings.CaptureBindingTitle"),
        ),
        content: KeyboardListener(
          focusNode: focusNode,
          autofocus: true,
          onKeyEvent: (keyEvent) {
            if (keyEvent is! KeyDownEvent) {
              return;
            }
            final key = keyEvent.logicalKey;
            if (_isModifierKey(key)) {
              return;
            }

            final hardwareKeyboard = HardwareKeyboard.instance;
            final newBinding = Keybinding(
              keyId: key.keyId,
              ctrl: hardwareKeyboard.isControlPressed,
              shift: hardwareKeyboard.isShiftPressed,
              alt: hardwareKeyboard.isAltPressed,
              meta: hardwareKeyboard.isMetaPressed,
            );
            Navigator.of(context).pop(newBinding);
          },
          child: Text(
            context.tr("SettingsScreen.KeybindingsSettings.CaptureBindingHint"),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.tr("SettingsScreen.Abort")),
          ),
        ],
      ),
    );

    focusNode.dispose();
    return binding;
  }

  bool _isModifierKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight ||
        key == LogicalKeyboardKey.altGraph ||
        key == LogicalKeyboardKey.metaLeft ||
        key == LogicalKeyboardKey.metaRight;
  }

  bool _isSameBinding(Keybinding a, Keybinding b) {
    return a.keyId == b.keyId &&
        a.ctrl == b.ctrl &&
        a.shift == b.shift &&
        a.alt == b.alt &&
        a.meta == b.meta;
  }

  Widget _getBindingsDisplay() {
    if (widget.bindings.isEmpty) {
      return Text(
        "SettingsScreen.KeybindingsSettings.NoBinding".tr(),
        style: TextStyle(fontStyle: FontStyle.italic),
      );
    }

    if (widget.bindings.length == 1) {
      return Text(_getBindingDisplay(widget.bindings.first));
    }

    return Text("${_getBindingDisplay(widget.bindings.first)}, ...");
  }

  String _getBindingDisplay(Keybinding b) =>
      "${b.ctrl ? "Ctrl + " : ""}${b.alt ? "Alt + " : ""}${b.shift ? "Shift + " : ""}${b.meta ? "Meta + " : ""}${LogicalKeyboardKey(b.keyId).keyLabel == " " ? "Space" : LogicalKeyboardKey(b.keyId).keyLabel}";
}

class NumberAppSetting extends StatefulAppSetting {
  const NumberAppSetting({
    super.key,
    required super.feature,
    required super.displayText,
    super.enabled,
    required this.value,
    required this.onValueChanged,
    required this.min,
    required this.max,
    this.stepSize,
    this.unit,
  });

  final double value;
  final Function(double) onValueChanged;
  final double min;
  final double max;
  final double? stepSize;
  final String? unit;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _NumberAppSettingState();
}

class _NumberAppSettingState extends StatefulAppSettingState<NumberAppSetting> {
  late double _currentValue;
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.value.clamp(widget.min, widget.max);
    _controller = TextEditingController(text: _formatValue(_currentValue));
    _focusNode = FocusNode()..addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant NumberAppSetting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value &&
        !_focusNode.hasFocus &&
        (_debounceTimer == null || !_debounceTimer!.isActive)) {
      _currentValue = widget.value.clamp(widget.min, widget.max);
      _controller.text = _formatValue(_currentValue);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  String _formatValue(double v) => v.toStringAsFixed(1);

  double _snapAndClamp(double raw) {
    final snapped = widget.stepSize == null
        ? raw
        : (raw / widget.stepSize!).round() * widget.stepSize!;
    return snapped.clamp(widget.min, widget.max).toDouble();
  }

  void _commitValue(double value) {
    _debounceTimer?.cancel();
    if ((value - widget.value).abs() > 0.0001) {
      widget.onValueChanged(value);
    }
  }

  void _handleFocusChange() {
    if (!_focusNode.hasFocus) {
      _commitFromText();
    }
  }

  void _commitFromText() {
    final parsed = double.tryParse(_controller.text.trim());
    if (parsed == null) {
      _controller.text = _formatValue(_currentValue);
      return;
    }
    final clamped = _snapAndClamp(parsed);
    setState(() {
      _currentValue = clamped;
      _controller.text = _formatValue(clamped);
    });
    _commitValue(clamped);
  }

  void _onSliderChanged(double newValue) {
    final snapped = _snapAndClamp(newValue);
    setState(() {
      _currentValue = snapped;
      _controller.text = _formatValue(snapped);
    });
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 220), () {
      _commitValue(_currentValue);
    });
  }

  void _onSliderChangeEnd(double newValue) {
    final snapped = _snapAndClamp(newValue);
    setState(() {
      _currentValue = snapped;
      _controller.text = _formatValue(snapped);
    });
    _commitValue(snapped);
  }

  @override
  Widget buildSetting(BuildContext context) {
    final divisions = widget.stepSize == null
        ? null
        : ((widget.max - widget.min) / widget.stepSize!).round();

    return Opacity(
      opacity: widget.enabled ? 1.0 : 0.45,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.displayText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: MuseCueColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 82,
                  height: 34,
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    enabled: widget.enabled,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d*$')),
                    ],
                    onSubmitted: (_) => _commitFromText(),
                    onTapOutside: (_) {
                      if (_focusNode.hasFocus) {
                        _focusNode.unfocus();
                      }
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: MuseCueColors.cardElevated,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 7,
                      ),
                      suffixText: widget.unit != null ? " ${widget.unit}" : null,
                      suffixStyle: TextStyle(
                        color: MuseCueColors.textSecondary,
                        fontSize: 11.5,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: Colors.white.withAlpha(24)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: Colors.white.withAlpha(24)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(
                          color: MuseCueColors.accentIndigo,
                          width: 1.3,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3.5,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: MuseCueColors.accentIndigo,
                inactiveTrackColor: Colors.white.withAlpha(28),
                thumbColor: Colors.white,
              ),
              child: Slider(
                value: _currentValue.clamp(widget.min, widget.max),
                min: widget.min,
                max: widget.max,
                divisions: divisions != null && divisions > 0 ? divisions : null,
                onChanged: widget.enabled ? _onSliderChanged : null,
                onChangeEnd: widget.enabled ? _onSliderChangeEnd : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DecimalPicker extends StatefulWidget {
  final double min;
  final double max;
  final double? stepSize;
  final double initialValue;
  final ValueChanged<double> onChanged;

  const DecimalPicker({
    required this.min,
    required this.max,
    this.stepSize,
    required this.initialValue,
    required this.onChanged,
    super.key,
  });

  @override
  State<DecimalPicker> createState() => _DecimalPickerState();
}

class _DecimalPickerState extends State<DecimalPicker> {
  late double value;
  late TextEditingController controller;

  @override
  void initState() {
    super.initState();
    value = widget.initialValue;
    controller = TextEditingController(text: value.toStringAsFixed(1));
  }

  void updateValue(double newValue) {
    setState(() {
      value = newValue;
      controller.text = value.toStringAsFixed(1);
    });
    widget.onChanged(value);
  }

  void onTextChanged(String text) {
    final parsed = double.tryParse(text);
    if (parsed != null) {
      final snapped = widget.stepSize == null
          ? parsed
          : (parsed / widget.stepSize!).round() * widget.stepSize!;
      final newValue = snapped.clamp(widget.min, widget.max);
      updateValue(newValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
          ],
          onSubmitted: onTextChanged,
          decoration: InputDecoration(
            labelText: context.tr("SettingsScreen.NumberAppSetting.Value"),
          ),
        ),
        Slider(
          value: value,
          min: widget.min,
          max: widget.max,
          divisions: widget.stepSize == null
              ? null
              : ((widget.max - widget.min) / widget.stepSize!).round(),
          onChanged: updateValue,
        ),
      ],
    );
  }
}

class ColorAppSetting extends StatefulAppSetting {
  const ColorAppSetting({
    super.key,
    required super.feature,
    required super.displayText,
    super.enabled,
    required this.value,
    required this.onValueChanged,
  });

  final Color value;
  final Function(Color) onValueChanged;

  @override
  ConsumerState<StatefulAppSetting> createState() => _ColorAppSettingState();
}

class _ColorAppSettingState extends StatefulAppSettingState<ColorAppSetting> {
  Color selectedValue = Colors.black;

  @override
  void initState() {
    selectedValue = widget.value;

    super.initState();
  }

  void _showDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(widget.displayText, style: TextStyle(fontSize: 18)),
        content: ColorPicker(
          pickersEnabled: const <ColorPickerType, bool>{
            ColorPickerType.both: false,
            ColorPickerType.primary: false,
            ColorPickerType.accent: false,
            ColorPickerType.bw: false,
            ColorPickerType.custom: true,
            ColorPickerType.wheel: true,
          },
          color: selectedValue,
          onColorChanged: (c) => selectedValue = c,
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              widget.onValueChanged(selectedValue);
              Navigator.pop(context);
            },
            child: Text(
              context.tr("SettingsScreen.NumberAppSetting.ElevatedButton_Save"),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget buildSetting(BuildContext context) {
    return ListTile(
      title: Text(
        widget.displayText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: widget.enabled
              ? MuseCueColors.textPrimary
              : MuseCueColors.textMuted,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      enabled: widget.enabled,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: widget.value,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withAlpha(110),
                width: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: Colors.white.withAlpha(110),
          ),
        ],
      ),
      subtitle: widget.enabled
          ? null
          : Text(context.tr("SettingsScreen.ColorAppSetting_Disabled")),
      onTap: widget.enabled ? () => _showDialog(context) : null,
    );
  }
}

class DialogAppSetting extends AppSetting {
  final Widget? dialogContent;
  final Function()? callback;
  final Future<void> Function(BuildContext context, WidgetRef ref)? onTap;

  const DialogAppSetting({
    super.key,
    required super.feature,
    required super.displayText,
    super.enabled,
    this.dialogContent,
    this.callback,
    this.onTap,
  });

  @override
  Widget buildSetting(BuildContext context, WidgetRef ref) {
    assert(
      onTap != null || dialogContent != null,
      'DialogAppSetting requires onTap or dialogContent.',
    );
    return _DialogCloseListener(
      onTap: enabled
          ? () => onTap == null ? _showDialog(context) : onTap!(context, ref)
          : null,
      callback: callback,
      child: ListTile(title: Text(displayText), enabled: enabled),
    );
  }

  Future<void> _showDialog(BuildContext context) async {
    if (dialogContent == null) {
      return;
    }
    await showDialog(context: context, builder: (_) => dialogContent!);
  }
}

class _DialogCloseListener extends StatelessWidget {
  final Widget child;
  final Future<void> Function()? onTap;
  final VoidCallback? callback;

  const _DialogCloseListener({required this.child, this.onTap, this.callback});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap == null
          ? null
          : () async {
              await onTap!();
              callback?.call();
            },
      child: child,
    );
  }
}
