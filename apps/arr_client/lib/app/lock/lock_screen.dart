library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'app_lock_controller.dart';
import 'device_lock.dart';

LockPrompt lockPrompt(BuildContext context) {
  final strings = AppLocalizations.of(context);
  return (title: strings.lockPromptTitle, reason: strings.lockUnlockReason);
}

String? lockProblem(AppLocalizations strings, LockAnswer answer) =>
    switch (answer) {
      LockAnswer.passed || LockAnswer.cancelled => null,
      LockAnswer.noScreenLock => strings.lockNoScreenLock,
      LockAnswer.tooManyAttempts => strings.lockTooManyAttempts,
      LockAnswer.failed => strings.lockFailed,
    };

class LockScreen extends StatelessWidget {
  const LockScreen({required this.lock, super.key});

  final AppLockController lock;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final problem = switch (lock.answer) {
      final answer? => lockProblem(strings, answer),
      null => null,
    };
    return Material(
      color: theme.colorScheme.surface,
      child: !lock.locked && !lock.waiting
          ? const SizedBox.expand()
          : SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(screenMargin(constraints.maxWidth)),
                    child: Column(
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 48,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 16),
                        Semantics(
                          header: true,
                          child: Text(
                            strings.lockTitle,
                            style: theme.textTheme.titleLarge,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        if (problem != null) ...[
                          const SizedBox(height: 16),
                          Semantics(
                            container: true,
                            liveRegion: true,
                            child: Text(problem, textAlign: TextAlign.center),
                          ),
                        ],
                        if (lock.waiting) ...[
                          const SizedBox(height: 16),
                          Text(
                            strings.lockWaiting,
                            textAlign: TextAlign.center,
                          ),
                        ],
                        if (lock.locked) ...[
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: lock.asking
                                ? null
                                : () => unawaited(
                                    lock.authenticate(lockPrompt(context)),
                                  ),
                            child: Text(strings.lockUnlock),
                          ),
                        ],
                        if (lock.waiting) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => unawaited(lock.restart()),
                            child: Text(strings.lockRestart),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
