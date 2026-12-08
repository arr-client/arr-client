library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'book_composition_block.dart';
import 'book_statistics_logic.dart';
import 'book_totals_block.dart';
import 'collection_statistics_screen.dart';

class BookStatisticsScreen extends ConsumerWidget {
  const BookStatisticsScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return CollectionStatisticsScreen(
      instanceId: instanceId,
      kind: MediaKind.author,
      empty: strings.statsEmptyLibraryBooks,
      content: (library, links, named) {
        final stats = BookStats.of(library.whereType<Author>());
        if (stats.authorCount == 0) return null;
        return [
          BookTotalsBlock(stats: stats, links: links),
          const SizedBox(height: 16),
          CollectionHeading(strings.statsLibraryHeading),
          BookCompositionBlock(
            stats: stats,
            links: links,
            profiles: named(ServerOptionKind.qualityProfile),
            tags: named(ServerOptionKind.tag),
          ),
        ];
      },
    );
  }
}
