library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'labels.dart';
import 'person_quick_sheet.dart';
import 'request_look.dart';
import 'seerr_source.dart';
import 'title_extras.dart';

enum CreditFilter { all, notInLibrary, movies, series }

const creditRailCap = 20;

bool inLibrary(DiscoveryTitle title) =>
    title.availability == Availability.available ||
    title.availability == Availability.partial ||
    title.availability4k == Availability.available ||
    title.availability4k == Availability.partial;

bool creditMatches(CreditFilter filter, PersonCredit credit) =>
    switch (filter) {
      CreditFilter.all => true,
      CreditFilter.notInLibrary => !inLibrary(credit.title),
      CreditFilter.movies => credit.title.mediaType == DiscoveryMediaType.movie,
      CreditFilter.series =>
        credit.title.mediaType == DiscoveryMediaType.series,
    };

List<PersonCredit> newestFirst(Iterable<PersonCredit> credits) {
  final indexed = [...credits].indexed.toList()
    ..sort((a, b) {
      final left = a.$2.title.releaseDate;
      final right = b.$2.title.releaseDate;
      if (left == null && right == null) return a.$1.compareTo(b.$1);
      if (left == null) return 1;
      if (right == null) return -1;
      final order = right.compareTo(left);
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  return [for (final (_, credit) in indexed) credit];
}

String creditFilterLabel(
  SeerrLocalizations strings,
  CreditFilter filter,
  int count,
) => switch (filter) {
  CreditFilter.all => strings.personFilterAll(count),
  CreditFilter.notInLibrary => strings.personFilterNotInLibrary(count),
  CreditFilter.movies => strings.personFilterMovies(count),
  CreditFilter.series => strings.personFilterSeries(count),
};

RequestLook? creditLook(SeerrLocalizations strings, DiscoveryTitle title) =>
    requestLook(
      strings,
      title.requestStatus,
      title.availability,
      forTitle: true,
    ) ??
    requestLook(
      strings,
      title.requestStatus4k,
      title.availability4k,
      forTitle: true,
    );

String creditWhen(SeerrLocalizations strings, DiscoveryTitle title) {
  final year = title.year;
  return year == null ? strings.personNoDate : '$year';
}

String creditLine(
  SeerrLocalizations strings,
  DiscoveryTitle title,
  String? role,
) {
  final when = creditWhen(strings, title);
  final named = serverText(role);
  return named == null ? when : strings.personCreditLine(when, named);
}

class CreditFilterRow extends StatelessWidget {
  const CreditFilterRow({
    required this.selected,
    required this.counts,
    required this.onSelected,
    super.key,
  });

  final CreditFilter selected;

  final Map<CreditFilter, int> counts;

  final ValueChanged<CreditFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: strings.personFilterGroup,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PosterRail.margin,
          vertical: 8,
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final filter in CreditFilter.values)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      MediaQuery.sizeOf(context).width - 2 * PosterRail.margin,
                ),
                child: WrappingChip.choice(
                  selected: selected == filter,
                  label: creditFilterLabel(
                    strings,
                    filter,
                    counts[filter] ?? 0,
                  ),
                  onSelected: (_) => onSelected(filter),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class CreditCard extends StatelessWidget {
  const CreditCard({
    required this.source,
    required this.credit,
    required this.width,
    required this.index,
    required this.count,
    required this.isStale,
    required this.onChanged,
    super.key,
  });

  final SeerrSource source;

  final PersonCredit credit;

  final double width;

  final int index;

  final int count;

  final bool isStale;

  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final title = credit.title;
    final look = creditLook(strings, title);
    final standard = requestLook(
      strings,
      title.requestStatus,
      title.availability,
      forTitle: true,
    );
    return PosterCard(
      kind: mediaKindOf(title.mediaType),
      images: [?title.poster],
      artwork: source.artwork,
      title: plain(title.title),
      width: width,
      reason: creditLine(strings, title, credit.role),
      chip: look == null
          ? null
          : PosterChip(
              icon: look.icon,
              label: standard == null ? strings.in4k(look.word) : look.word,
              color: ItemStateColors.dark.of(look.state).accent,
            ),
      index: index,
      count: count,
      onTap: () => unawaited(_open(context)),
      onLongPress: () => unawaited(_quick(context)),
      longPressLabel: look == null
          ? strings.personQuickActionRequest
          : strings.personQuickActionLook,
    );
  }

  Future<void> _open(BuildContext context) async {
    await context.push<void>(
      source.discovery.detailRoute(credit.title).location,
    );
    onChanged();
  }

  Future<void> _quick(BuildContext context) async {
    final choice = await showPersonQuickSheet(
      context,
      source: source,
      credit: credit,
      isStale: isStale,
    );
    if (!context.mounted) return;
    switch (choice) {
      case PersonQuickChoice.open:
        await _open(context);
      case PersonQuickChoice.request:
        await context.push<void>(
          source.requests.requestRoute(credit.title, is4k: false).location,
        );
        onChanged();
      case null:
    }
  }
}

class CreditSection {
  const CreditSection({
    required this.heading,
    required this.source,
    required this.credits,
    required this.expanded,
    required this.onToggle,
    required this.isStale,
    required this.onChanged,
  });

  final String heading;

  final SeerrSource source;

  final List<PersonCredit> credits;

  final bool expanded;

  final VoidCallback onToggle;

  final bool isStale;

  final VoidCallback onChanged;

  CreditCard _card(double width, int index, {required int count}) => CreditCard(
    key: ValueKey((
      credits[index].title.mediaType,
      credits[index].title.tmdbId,
      credits[index].role,
    )),
    source: source,
    credit: credits[index],
    width: width,
    index: index,
    count: count,
    isStale: isStale,
    onChanged: onChanged,
  );

  List<Widget> slivers(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final capped = credits.length > creditRailCap;
    if (!expanded) {
      final shown = capped ? creditRailCap : credits.length;
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: PosterRail(
              title: heading,
              note: capped
                  ? strings.personShowing(shown, credits.length)
                  : null,
              itemCount: shown,
              withReason: true,
              onSeeAll: capped ? onToggle : null,
              itemBuilder: (context, index, width) =>
                  _card(width, index, count: shown),
            ),
          ),
        ),
      ];
    }
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            PosterRail.margin,
            16,
            PosterRail.margin,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  heading,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: CinemaText.railHeading(context),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: onToggle,
                child: Semantics(
                  label: strings.personFewerSpoken(heading),
                  excludeSemantics: true,
                  child: Text(strings.personFewer),
                ),
              ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
        sliver: SliverLayoutBuilder(
          builder: (context, constraints) {
            const gap = PosterCard.gap;
            final wanted = PosterCard.widthFor(
              MediaQuery.sizeOf(context).width,
            );
            final room = constraints.crossAxisExtent;
            final columns = ((room + gap) / (wanted + gap)).floor().clamp(
              1,
              100,
            );
            final width = (room - gap * (columns - 1)) / columns;
            return SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: gap,
                mainAxisSpacing: gap,
                mainAxisExtent: PosterCard.heightFor(
                  context,
                  width: width,
                  reason: true,
                ),
              ),
              itemCount: credits.length,
              itemBuilder: (context, index) =>
                  _card(width, index, count: credits.length),
            );
          },
        ),
      ),
    ];
  }
}
