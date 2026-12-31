library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'hidden_titles_data.dart';

class HiddenNote extends ConsumerWidget {
  const HiddenNote({
    required this.mediaType,
    required this.tmdbId,
    required this.title,
    super.key,
  });

  final DiscoveryMediaType mediaType;

  final int tmdbId;

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(
      hiddenTitlesProvider.select((state) => state.contains(mediaType, tmdbId)),
    );
    if (!hidden) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.visibility_off_outlined,
                size: MediaQuery.textScalerOf(context).scale(16),
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                strings.hiddenNote,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        Semantics(
          label: strings.hiddenShowAgainSpoken(title),
          button: true,
          excludeSemantics: true,
          onTap: () => unawaited(
            ref.read(hiddenTitlesProvider.notifier).show(mediaType, tmdbId),
          ),
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            onPressed: () => unawaited(
              ref.read(hiddenTitlesProvider.notifier).show(mediaType, tmdbId),
            ),
            child: Text(strings.hiddenShowAgain),
          ),
        ),
      ],
    );
  }
}
