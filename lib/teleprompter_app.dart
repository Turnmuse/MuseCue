import 'package:drift/drift.dart' hide Column;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/features/mcp/mcp_provider.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/banner_provider.dart';
import 'package:musecue/providers/database_provider.dart';
import 'package:musecue/providers/feature_provider.dart';
import 'package:musecue/providers/router_provider.dart';
import 'package:musecue/providers/script_provider.dart';
import 'package:musecue/providers/talker_provider.dart';
import 'package:musecue/services/script_service.dart';
import 'package:musecue/ui/widgets/banner_listener.dart';
import 'package:musecue/ui/widgets/themed_app.dart';

class TeleprompterApp extends ConsumerStatefulWidget {
  const TeleprompterApp({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _TeleprompterAppState();
}

class _TeleprompterAppState extends ConsumerState<TeleprompterApp> {
  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (PlatformCapabilities.isDesktop) {
        // Initialize desktop window preferences & local MCP server once without
        // triggering full MaterialApp rebuilds on window resize or tool calls.
        ref.read(desktopWindowProvider);
        ref.read(mcpServerProvider);
      }
      final talker = ref.read(talkerProvider);

      final res = await ref.read(featuresProvider.notifier).bootstrap();

      if (!res) {
        talker.warning(
          'Feature bootstrap returned false - invalidating featuresProvider',
        );
        ref.invalidate(featuresProvider);
      } else {
        talker.info('Feature bootstrap succeeded');
      }

      if (ref
          .watch(featuresProvider)
          .features
          .contains(Feature.ephemeralScript)) {
        final ephemeralScriptsFilter = ref
            .read(databaseManagersProvider)
            .scriptModel
            .filter((f) => f.ephemeral.equals(true));
        final ephemeralScripts = await ephemeralScriptsFilter.get();

        final scriptService = ref.read(scriptServiceProvider.notifier);

        if (ephemeralScripts.isEmpty) {
          talker.info('No ephemeral script found - creating one');
          final newEphemeralScriptId = await scriptService.createEphemeral();
          final newEphemeralScript = await ref
              .read(scriptServiceProvider.notifier)
              .loadScript(newEphemeralScriptId);
          ref.read(scriptProvider.notifier).loadScript(newEphemeralScript);
        } else if (ephemeralScripts.length > 1) {
          talker.error(
            'Multiple ephemeral scripts found (count: ${ephemeralScripts.length}) - resetting',
          );
          if (mounted) {
            ref
                .read(bannerMessageProvider.notifier)
                .set(
                  "Multiple ephemeral scripts were found. Creating empty new ephemeral script. This is a bug in MuseCue, please report it to the author.",
                );
          }

          ephemeralScriptsFilter.update((o) => o(ephemeral: Value(false)));
          final newEphemeralScriptId = await scriptService.createEphemeral();
          final newEphemeralScript = await ref
              .read(scriptServiceProvider.notifier)
              .loadScript(newEphemeralScriptId);
          ref.read(scriptProvider.notifier).loadScript(newEphemeralScript);
        } else {
          final ephemeralScript = ephemeralScripts.single;
          talker.info('Ephemeral script loaded: id=${ephemeralScript.id}');
          final scriptProviderNotifier = ref.read(scriptProvider.notifier);
          scriptProviderNotifier.loadScript(ephemeralScript);
          scriptProviderNotifier.setIsSaved(ephemeralScript.scriptText == "");
        }
      }
    });

    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return ThemedApp(
      routerConfig: ref.watch(museCueRouterProvider),
      builder: (context, child) => BannerListener(
        child:
            child ??
            const SizedBox.shrink(child: SpinKitRing(color: kBrandTeal)),
      ),
    );
  }
}
