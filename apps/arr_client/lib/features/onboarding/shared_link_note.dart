library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/shared_link_listener.dart';
import '../../src/l10n/generated/app_localizations.dart';

class SharedLinkHold extends ConsumerWidget {
  const SharedLinkHold({
    required this.hasServices,
    required this.child,
    super.key,
  });

  final bool hasServices;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(pendingShareProvider);
    if (location == null) return child;
    final strings = AppLocalizations.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final pending = ref.read(pendingShareProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.45,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(margin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    hasServices
                        ? strings.sharedLinkWaiting
                        : strings.sharedLinkWaitingNoService,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (hasServices)
                      FilledButton(
                        onPressed: () {
                          pending.clear();
                          unawaited(context.push<void>(location));
                        },
                        child: Text(strings.sharedLinkOpen),
                      ),
                    TextButton(
                      onPressed: pending.clear,
                      child: Text(strings.sharedLinkForget),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
