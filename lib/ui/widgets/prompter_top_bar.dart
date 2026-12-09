import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tiefprompt/providers/script_provider.dart';

class PrompterTopBar extends ConsumerWidget {
  const PrompterTopBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final script = ref.watch(scriptProvider);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final barBackground = onSurface.computeLuminance() > 0.5
        ? Colors.black.withAlpha(210)
        : Colors.white.withAlpha(220);

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          color: barBackground,
          border: Border(
            bottom: BorderSide(color: onSurface.withAlpha(45), width: 1),
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 12.0),
        child: SafeArea(
          bottom: false,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              IconButton(
                icon: Icon(Icons.close, color: onSurface),
                onPressed: () async {
                  await SystemChrome.setPreferredOrientations([
                    DeviceOrientation.portraitUp,
                  ]);
                  await SystemChrome.setEnabledSystemUIMode(
                    SystemUiMode.manual,
                    overlays: SystemUiOverlay.values,
                  );
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
              Expanded(
                child: Text(
                  script.title ?? context.tr("empty_title"),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 20, color: onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
