import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/ui/theme/musecue_design.dart';
import 'package:musecue/ui/widgets/async_settings_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/models/keybinding.dart';
import 'package:musecue/providers/keybinding_provider.dart';
import 'package:musecue/ui/widgets/app_settings.dart';

class KeybindingsSettingsScreen extends ConsumerWidget {
  const KeybindingsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keybindings = ref.watch(keybindingsProvider);

    return AsyncSettingsBuilder(
      state: keybindings,
      screenTitle: context.tr("SettingsScreen.KeybindingsSettings.Title"),
      builder: (ref, value) => MuseCuePageScaffold(
        title: context.tr("SettingsScreen.KeybindingsSettings.Title"),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            MuseCueCard(
              child: Column(
                children: [
                  ...CommandAction.values.map((b) {
                    return KeybindingAppSetting(
                      key: Key(
                        "KeybindingsSettingsScreen.KeybindingAppSetting_${b.name}",
                      ),
                      feature: Feature.keybindings,
                      displayText: context.tr(
                        "SettingsScreen.KeybindingsSettings.${b.name}",
                      ),
                      bindings: value.keybindings
                          .where((k) => k.$1 == b)
                          .map((e) => e.$2)
                          .toList(),
                      bindingAction: b,
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 14),
            MuseCueCard(
              borderColor: MuseCueColors.danger.withAlpha(65),
              child: ListTile(
                leading: const MuseCueIconBadge(
                  icon: Icons.restart_alt_rounded,
                  color: MuseCueColors.danger,
                ),
                title: Text(
                  context.tr("SettingsScreen.KeybindingsSettings.ResetBindings"),
                  style: const TextStyle(
                    color: Color(0xFFFCA5A5),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  ref.read(keybindingsProvider.notifier).resetToDefaults();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
