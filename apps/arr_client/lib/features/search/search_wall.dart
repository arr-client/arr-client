library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../discover/discover_quick_press.dart';
import 'search_hit.dart';
import 'search_standing.dart';

const searchWallLargeText = 2.0;

const searchWallPosterGrowth = 1.5;

typedef SearchWallShape = ({int columns, double poster});

SearchWallShape searchWallShape({
  required double available,
  required double screenWidth,
  required double textScale,
}) {
  const gap = PosterCard.gap;
  final target = PosterCard.widthFor(screenWidth);
  var columns = ((available + gap) / (target + gap)).floor();
  if (textScale >= searchWallLargeText && columns > 2) columns = 2;
  if (columns < 1) columns = 1;
  final fitted = (available - gap * (columns - 1)) / columns;
  final poster = fitted > target * searchWallPosterGrowth
      ? target * searchWallPosterGrowth
      : fitted;
  return (columns: columns, poster: poster);
}

String searchStandingWord(AppLocalizations strings, SearchStanding standing) =>
    switch (standing) {
      SearchStanding.inLibrary => strings.searchStandingInLibrary,
      SearchStanding.available => strings.searchStandingAvailable,
      SearchStanding.partlyAvailable => strings.searchStandingPartlyAvailable,
      SearchStanding.requested => strings.searchStandingRequested,
      SearchStanding.add => strings.searchStandingAdd,
      SearchStanding.request => strings.searchStandingRequest,
    };

ItemState searchStandingState(SearchStanding standing) => switch (standing) {
  SearchStanding.inLibrary || SearchStanding.available => ItemState.downloaded,
  SearchStanding.partlyAvailable => ItemState.partial,
  SearchStanding.requested => ItemState.unreleased,
  SearchStanding.add || SearchStanding.request => ItemState.unmonitored,
};

class SearchWallSliver extends StatelessWidget {
  const SearchWallSliver({
    required this.hits,
    required this.scope,
    required this.margin,
    required this.screenWidth,
    required this.available,
    required this.onOpen,
    required this.pressOf,
    super.key,
  });

  final List<SearchHit> hits;

  final ProfileScope scope;

  final double margin;

  final double screenWidth;

  final double available;

  final VoidCallback? Function(SearchHit hit) onOpen;

  final QuickPress? Function(
    BuildContext context,
    SearchHit hit,
    PosterChip? held,
  )
  pressOf;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final shape = searchWallShape(
      available: available,
      screenWidth: screenWidth,
      textScale: MediaQuery.textScalerOf(context).scale(14) / 14,
    );
    final extent = PosterCard.heightFor(
      context,
      width: shape.poster,
      reason: true,
    );
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(margin, 8, margin, 8),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: shape.columns,
          mainAxisSpacing: PosterCard.gap,
          crossAxisSpacing: PosterCard.gap,
          mainAxisExtent: extent,
        ),
        itemCount: hits.length,
        itemBuilder: (context, index) {
          final hit = hits[index];
          final id = hit.artworkInstanceId;
          final standing = searchStandingOf(hit);
          final word = standing == null
              ? null
              : searchStandingWord(strings, standing);
          final details = [
            ?hit.parentTitle,
            if (hit.year case final year?) '$year',
          ].join(', ');
          final open = onOpen(hit);
          final press = pressOf(
            context,
            hit,
            standing == SearchStanding.inLibrary && word != null
                ? PosterChip(
                    icon: searchStandingState(standing!).stateIcon,
                    label: word,
                  )
                : null,
          );
          return Align(
            alignment: AlignmentDirectional.topStart,
            child: PosterCard(
              kind: hit.kind,
              images: hit.images,
              artwork: id == null ? null : scope.instance(id)?.context.artwork,
              title: hit.title,
              width: shape.poster,
              reason: details,
              spokenReason: word == null
                  ? details
                  : details.isEmpty
                  ? word
                  : strings.searchWallSpoken(details, word),
              corner: standing == null
                  ? null
                  : CoverStateChip(
                      state: searchStandingState(standing),
                      word: word!,
                      limit: shape.poster - 8,
                      tooltip: false,
                    ),
              index: index,
              count: hits.length,
              onTap: open,
              onLongPress: press?.onLongPress ?? open,
              longPressLabel: press?.longPressLabel,
            ),
          );
        },
      ),
    );
  }
}
