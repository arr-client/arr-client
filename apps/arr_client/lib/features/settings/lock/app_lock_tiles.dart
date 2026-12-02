/// Turning app lock on and off, and its delay (FR-063).
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/lock/device_lock.dart';
import '../../../app/lock/lock_screen.dart';
import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';

/// The delays offered, in seconds.
const lockDelays = [0, 30, 60, 300, 900];

String _delayText(AppLocalizations strings, int seconds) => switch (seconds) {
  0 => strings.lockDelayNow,
  _ when seconds % 60 == 0 => strings.lockDelayMinutes(seconds ~/ 60),
  _ => strings.lockDelaySeconds(seconds),
};

/// The switch of Settings for app lock. Every change of app lock asks the user
/// to authenticate first, so that it is only turned on where it can be passed,
/// and not turned off by whoever finds the app open.
class AppLockTile extends ConsumerWidget {
  const AppLockTile({required this.contentPadding, super.key});

  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final lock = ref.watch(preferencesProvider.select((p) => p.appLock));
    // Before Android 11 app lock is not offered, and is never on.
    final supported = ref.watch(appServicesProvider).lock.supported;
    return SwitchListTile(
      contentPadding: contentPadding,
      secondary: const Icon(Icons.lock_outline),
      title: Text(strings.lockSetting),
      subtitle: Text(
        supported ? strings.lockSettingSummary : strings.lockNeedsNewerAndroid,
      ),
      value: supported && lock.enabled,
      onChanged: !supported
          ? null
          : (enabled) => unawaited(
              _change(
                context,
                ref,
                AppLock(enabled: enabled, delaySeconds: lock.delaySeconds),
              ),
            ),
    );
  }
}

/// How long the app may be away before it locks; nothing while app lock is off.
class AppLockDelayTile extends ConsumerWidget {
  const AppLockDelayTile({required this.contentPadding, super.key});

  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final lock = ref.watch(preferencesProvider.select((p) => p.appLock));
    if (!lock.enabled) return const SizedBox.shrink();
    return ListTile(
      contentPadding: contentPadding,
      leading: const Icon(Icons.timer_outlined),
      title: Text(strings.lockDelay),
      subtitle: Text(_delayText(strings, lock.delaySeconds)),
      onTap: () => unawaited(_chooseDelay(context, ref, lock)),
    );
  }

  Future<void> _chooseDelay(
    BuildContext context,
    WidgetRef ref,
    AppLock lock,
  ) async {
    final seconds = await showDialog<int>(
      context: context,
      builder: (context) {
        final strings = AppLocalizations.of(context);
        return SimpleDialog(
          title: Text(strings.lockDelay),
          children: [
            RadioGroup<int>(
              groupValue: lock.delaySeconds,
              onChanged: (chosen) => Navigator.of(context).pop(chosen),
              child: Column(
                children: [
                  for (final value in lockDelays)
                    RadioListTile<int>(
                      value: value,
                      title: Text(_delayText(strings, value)),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
    if (seconds == null || seconds == lock.delaySeconds || !context.mounted) {
      return;
    }
    await _change(context, ref, AppLock(enabled: true, delaySeconds: seconds));
  }
}

/// Saves [wanted] once the user has authenticated.
Future<void> _change(
  BuildContext context,
  WidgetRef ref,
  AppLock wanted,
) async {
  final strings = AppLocalizations.of(context);
  final services = ref.read(appServicesProvider);
  final messenger = ScaffoldMessenger.of(context);
  void say(String message, {SnackBarAction? action}) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message), action: action));
    }
  }

  // The system's dialog would cover this, so an earlier question is not shown
  // and may never be answered.
  if (services.lock.asking) {
    say(
      strings.lockStuck,
      action: SnackBarAction(
        label: strings.lockRestart,
        onPressed: () => unawaited(services.lock.restart()),
      ),
    );
    return;
  }

  final answer = await services.lock.authenticate((
    title: strings.lockSetting,
    reason: strings.lockChangeReason,
  ));
  if (answer != LockAnswer.passed) {
    if (lockProblem(strings, answer) case final problem?) say(problem);
    return;
  }
  try {
    // The app follows what is saved.
    await services.preferences.setAppLock(wanted);
  } catch (error) {
    // The type only, as everywhere in the log.
    services.log.log(
      LogLevel.warning,
      'App lock could not be saved (${error.runtimeType})',
    );
    say(strings.changeFailed);
  }
}
