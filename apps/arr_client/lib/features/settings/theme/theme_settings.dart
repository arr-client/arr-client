/// The theme choices of Settings (FR-064).
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/dynamic_color_support.dart';
import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';

/// Light, dark or the system's choice, true black and dynamic colour. The app
/// follows what is saved, so each applies at once.
class ThemeSettings extends ConsumerWidget {
  const ThemeSettings({required this.padding, super.key});

  /// The screen margin.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final preferences = ref.watch(preferencesProvider);
    final repository = ref.watch(appServicesProvider).preferences;
    final dynamicColor = DynamicColorSupport.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: padding.add(const EdgeInsets.only(top: 16, bottom: 8)),
          child: Semantics(
            header: true,
            child: Text(
              strings.settingsTheme,
              style: theme.textTheme.titleSmall,
            ),
          ),
        ),
        RadioGroup<AppThemeMode>(
          groupValue: preferences.themeMode,
          onChanged: (chosen) {
            if (chosen != null) {
              unawaited(
                _save(context, ref, () => repository.setThemeMode(chosen)),
              );
            }
          },
          child: Column(
            children: [
              for (final value in AppThemeMode.values)
                RadioListTile<AppThemeMode>(
                  contentPadding: padding,
                  value: value,
                  title: Text(switch (value) {
                    AppThemeMode.system => strings.themeSystem,
                    AppThemeMode.light => strings.themeLight,
                    AppThemeMode.dark => strings.themeDark,
                  }),
                ),
            ],
          ),
        ),
        SwitchListTile(
          contentPadding: padding,
          secondary: const Icon(Icons.contrast),
          title: Text(strings.themeTrueBlack),
          value: preferences.trueBlack,
          onChanged: (value) => unawaited(
            _save(context, ref, () => repository.setTrueBlack(value)),
          ),
        ),
        // Without colours from the device the switch is off and cannot be
        // turned, and what was saved is left as it is.
        SwitchListTile(
          contentPadding: padding,
          secondary: const Icon(Icons.palette_outlined),
          title: Text(strings.themeDynamicColor),
          subtitle: dynamicColor
              ? null
              : Text(strings.themeDynamicColorUnavailable),
          value: dynamicColor && preferences.dynamicColor,
          onChanged: dynamicColor
              ? (value) => unawaited(
                  _save(context, ref, () => repository.setDynamicColor(value)),
                )
              : null,
        ),
      ],
    );
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() write,
  ) async {
    final strings = AppLocalizations.of(context);
    final services = ref.read(appServicesProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await write();
    } catch (error) {
      // The type only, as everywhere in the log.
      services.log.log(
        LogLevel.warning,
        'The theme could not be saved (${error.runtimeType})',
      );
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(strings.changeFailed)));
      }
    }
  }
}
