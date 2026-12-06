library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';

class DisplaySettings extends ConsumerWidget {
  const DisplaySettings({required this.padding, super.key});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final display = ref.watch(preferencesProvider.select((p) => p.display));
    final repository = ref.watch(appServicesProvider).preferences;

    Widget heading(String text) => Padding(
      padding: padding.add(const EdgeInsets.only(top: 16, bottom: 8)),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.titleSmall),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(strings.settingsDisplay),
        SwitchListTile(
          contentPadding: padding,
          secondary: const Icon(Icons.update),
          title: Text(strings.displayRelativeDates),
          subtitle: Text(strings.displayRelativeDatesHint),
          value: display.relativeDates,
          onChanged: (value) => unawaited(
            _save(context, ref, () => repository.setRelativeDates(value)),
          ),
        ),
        heading(strings.displayTimeFormat),
        RadioGroup<TimeFormat>(
          groupValue: display.timeFormat,
          onChanged: (chosen) {
            if (chosen != null) {
              unawaited(
                _save(context, ref, () => repository.setTimeFormat(chosen)),
              );
            }
          },
          child: Column(
            children: [
              for (final value in TimeFormat.values)
                RadioListTile<TimeFormat>(
                  contentPadding: padding,
                  value: value,
                  title: Text(switch (value) {
                    TimeFormat.system => strings.displayTimeSystem,
                    TimeFormat.twelveHour => strings.displayTimeTwelve,
                    TimeFormat.twentyFourHour => strings.displayTimeTwentyFour,
                  }),
                ),
            ],
          ),
        ),
        heading(strings.displayFirstWeekday),
        RadioGroup<FirstWeekday>(
          groupValue: display.firstWeekday,
          onChanged: (chosen) {
            if (chosen != null) {
              unawaited(
                _save(context, ref, () => repository.setFirstWeekday(chosen)),
              );
            }
          },
          child: Column(
            children: [
              for (final value in FirstWeekday.values)
                RadioListTile<FirstWeekday>(
                  contentPadding: padding,
                  value: value,
                  title: Text(switch (value) {
                    FirstWeekday.system => strings.displayWeekdaySystem,
                    FirstWeekday.monday => strings.displayWeekdayMonday,
                    FirstWeekday.sunday => strings.displayWeekdaySunday,
                    FirstWeekday.saturday => strings.displayWeekdaySaturday,
                  }),
                ),
            ],
          ),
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
      services.log.log(
        LogLevel.warning,
        'The display preferences could not be saved (${error.runtimeType})',
      );
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(strings.changeFailed)));
      }
    }
  }
}
