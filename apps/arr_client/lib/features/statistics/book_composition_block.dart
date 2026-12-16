library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'book_missing_card.dart';
import 'book_statistics_logic.dart';
import 'book_totals_block.dart';
import 'chart_card.dart';
import 'chart_cards.dart';
import 'group_chart.dart';
import 'stat_links.dart';
import 'statistics_logic.dart';
import 'totals_block.dart';

class BookCompositionBlock extends StatelessWidget {
  const BookCompositionBlock({
    required this.stats,
    required this.profiles,
    required this.tags,
    this.links,
    super.key,
  });

  final BookStats stats;
  final Map<int, String> profiles;
  final Map<int, String> tags;
  final StatLinks? links;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final books = stats.booksOnDisk + stats.missingBooks;

    Widget ranked(
      String title,
      List<StatGroup> groups,
      String Function(Object key) name, {
      VoidCallback? Function(Object key)? open,
    }) => rankedCard(
      context,
      title: title,
      groups: groups,
      name: name,
      open: open,
      openLabel: strings.statsOpenAuthorsIn,
      countHeading: strings.statsColAuthors,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        partsCard(context, strings.statsChartBooks, [
          statPart(
            context,
            strings.statsBooksOnDisk,
            stats.booksOnDisk,
            ItemState.downloaded.stateIcon,
            colors.downloaded,
            books,
            open: links?.state({ItemState.downloaded, ItemState.partial}),
            openLabel: strings.statsOpenBooksOnDisk(stats.booksOnDisk),
          ),
          statPart(
            context,
            strings.statsBooksMissing,
            stats.missingBooks,
            ItemState.missing.stateIcon,
            colors.missing,
            books,
            open: missingBooksLink(links),
            openLabel: strings.statsOpenBooksMissing(stats.missingBooks),
          ),
        ], countHeading: strings.statsColBooks),
        MostMissingCard(stats: stats, links: links),
        ranked(
          strings.statsChartAuthorProfiles,
          stats.byProfile,
          (key) => profiles[key] ?? strings.statsUnnamedProfile(key as int),
          open: (key) => links?.profile(key as int),
        ),
        _SizeCard(stats: stats),
        ranked(
          strings.statsChartAuthorTags,
          stats.byTag,
          (key) => tags[key] ?? strings.statsUnnamedTag(key as int),
          open: (key) => links?.tag(key as int),
        ),
      ],
    );
  }
}

class _SizeCard extends StatelessWidget {
  const _SizeCard({required this.stats});

  final BookStats stats;

  @override
  Widget build(BuildContext context) {
    final rows = stats.biggest;
    if (rows.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final palette = ChartPalette.ofContext(context);
    final total = stats.sizeOnDisk;
    final slices = [
      for (final row in rows)
        ChartSlice(
          label: row.title,
          count: row.size,
          share: percentText(context, percentOf(row.size, total)),
          valueText: strings.statsSizeShare(
            formatBytes(context, row.size),
            percentText(context, percentOf(row.size, total)),
          ),
          color: palette.at(0),
        ),
    ];
    return ChartCard(
      title: strings.statsChartAuthorSize,
      chart: GroupBars(slices: slices),
      columns: [
        strings.statsColName,
        strings.statsColBooks,
        strings.statsColSize,
      ],
      rows: [
        for (final row in rows)
          [
            row.title,
            countText(context, row.books),
            formatBytes(context, row.size),
          ],
      ],
    );
  }
}
