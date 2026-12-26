import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/cinema_text.dart';
import 'poster_card.dart';
import 'read_stamp.dart';

typedef PosterRailItem = Widget Function(
  BuildContext context,
  int index,
  double width,
);

class PosterRail extends StatelessWidget {
  const PosterRail({
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    this.onSeeAll,
    this.readAt,
    this.withReason = false,
    this.square = false,
    this.extraHeight = 0,
    this.note,
    super.key,
  });

  final String title;

  final int itemCount;

  final PosterRailItem itemBuilder;

  final VoidCallback? onSeeAll;

  final DateTime? readAt;

  final bool withReason;

  final bool square;

  final double extraHeight;

  final String? note;

  static const margin = 16.0;

  static const _largeText = 2.0;

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final height = PosterCard.heightFor(
      context,
      width: width,
      reason: withReason,
      square: square,
    );
    final stacked =
        MediaQuery.textScalerOf(context).scale(14) / 14 >= _largeText;
    final seeAll = onSeeAll;
    final stamp = readAt;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: CinemaText.railHeading(context),
          ),
        ),
        if (note case final note?)
          Text(note, style: CinemaText.reason(context)),
        if (stamp != null) ReadStamp(readAt: stamp),
      ],
    );
    final button = seeAll == null
        ? null
        : TextButton(
            onPressed: seeAll,
            child: Semantics(
              label: l10n.posterRailSeeAllOf(title),
              excludeSemantics: true,
              child: Text(l10n.posterRailSeeAll),
            ),
          );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.posterRailLabel(title, itemCount),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: margin),
            child: stacked || button == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [heading, ?button],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: heading),
                      button,
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: height + extraHeight,
            child: FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemExtent: width + PosterCard.gap,
                padding: const EdgeInsetsDirectional.only(start: margin),
                itemCount: itemCount,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsetsDirectional.only(
                    end: PosterCard.gap,
                  ),
                  child: itemBuilder(context, index, width),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
