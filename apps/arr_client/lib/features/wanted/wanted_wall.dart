library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../library/library_tiles.dart' show libraryHeroTag;
import '../library/state_appearance.dart';
import '../search/search_wall.dart' show searchWallShape;
import 'wanted_tile.dart';

const wantedWallReasonLines = 3;

class WantedWallSliver extends StatelessWidget {
  const WantedWallSliver({
    required this.items,
    required this.sort,
    required this.scope,
    required this.margin,
    required this.screenWidth,
    required this.available,
    required this.selected,
    required this.offered,
    required this.onOpen,
    required this.onToggle,
    required this.onQuick,
    super.key,
  });

  final List<LibraryItem> items;

  final WantedSort sort;

  final ProfileScope? scope;

  final double margin;

  final double screenWidth;

  final double available;

  final Set<ItemRef>? selected;

  final Set<ItemRef> offered;

  final void Function(LibraryItem item) onOpen;

  final void Function(LibraryItem item) onToggle;

  final void Function(LibraryItem item) onQuick;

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
      extraReasonLines: wantedWallReasonLines,
    );
    final now = DateTime.now();
    final choosing = selected != null;
    return SliverPadding(
      padding: EdgeInsetsDirectional.fromSTEB(margin, 8, margin, 8),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: shape.columns,
          mainAxisSpacing: PosterCard.gap,
          crossAxisSpacing: PosterCard.gap,
          mainAxisExtent: extent,
        ),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          final canSearch = offered.contains(item.ref);
          final picked = selected?.contains(item.ref) ?? false;
          final word = item.state.label(strings);
          final lead = wantedCardNumber(context, strings, item);
          final when = wantedWhen(context, strings, item, sort, now);
          final reason = [?lead, ?when?.$1].join(' · ');
          final spoken = [
            ?lead,
            ?when?.$2,
            word,
            if (choosing)
              picked
                  ? strings.wantedCardSelected
                  : strings.wantedCardNotSelected,
          ].join(', ');
          final toggle = canSearch ? () => onToggle(item) : null;
          return Align(
            alignment: AlignmentDirectional.topStart,
            child: Stack(
              children: [
                PosterCard(
                  key: ValueKey(item.ref),
                  kind: item.ref.kind,
                  images: item.images,
                  artwork: scope
                      ?.instance(item.ref.instanceId)
                      ?.context
                      .artwork,
                  title: wantedCardTitle(strings, item),
                  width: shape.poster,
                  reason: reason,
                  spokenReason: spoken,
                  extraReasonLines: wantedWallReasonLines,
                  corner: CoverStateChip(
                    state: item.state,
                    word: word,
                    limit: shape.poster - 8,
                    tooltip: false,
                  ),
                  index: index,
                  count: items.length,
                  onTap: choosing ? toggle : () => onOpen(item),
                  heroTag: choosing ? null : libraryHeroTag(item.ref),
                  onLongPress: choosing ? toggle : () => onQuick(item),
                  longPressLabel: strings.wantedQuickActions,
                ),
                if (choosing)
                  PositionedDirectional(
                    top: 4,
                    start: 4,
                    child: ExcludeSemantics(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          picked
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: picked
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
