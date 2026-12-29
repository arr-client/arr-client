library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../artwork/row_thumbnail.dart';
import 'guide_rows.dart';
import 'merge.dart';

const monthCellPosterCap = 3;
const monthCellPostersFrom = 64.0;
const monthCellPosterMax = 28.0;
const monthStripPosterWidth = 48.0;
const monthPosterFrame = 1.5;
const monthPosterGap = 2.0;
const monthGridSidePadding = 8.0;
const monthCellInset = 6.0;

const monthGridMinWidth = 7 * 48.0 + monthGridSidePadding;

double monthCellWidth(double gridWidth) =>
    ((gridWidth < monthGridMinWidth ? monthGridMinWidth : gridWidth) -
        monthGridSidePadding) /
    7;

bool monthCellsShowPosters(double cellWidth) =>
    cellWidth >= monthCellPostersFrom;

double monthCellPosterWidth(double cellWidth) {
  final fitted =
      (cellWidth - monthCellInset - monthPosterGap * (monthCellPosterCap - 1)) /
      monthCellPosterCap;
  return fitted < monthCellPosterMax ? fitted : monthCellPosterMax;
}

List<MediaImage> monthPictures(CalendarEvent event) => [
  for (final image in event.images)
    if (image.type == MediaImageType.poster ||
        image.type == MediaImageType.cover)
      image,
];

class MonthPoster extends StatelessWidget {
  const MonthPoster({
    required this.release,
    required this.now,
    required this.width,
    super.key,
  });

  final DatedRelease release;
  final DateTime now;
  final double width;

  @override
  Widget build(BuildContext context) {
    final event = release.event;
    final tone = guideTone(context, release, now);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: tone.accent, width: monthPosterFrame),
        borderRadius: BorderRadius.circular(5),
      ),
      child: PosterThumbnail(
        instanceId: event.itemRef.instanceId,
        kind: switch (event.itemRef.kind) {
          MediaKind.episode => MediaKind.series,
          final kind => kind,
        },
        images: monthPictures(event),
        title: event.groupTitle ?? event.title,
        width: width - 2 * monthPosterFrame,
      ),
    );
  }
}

class CellPosters extends StatelessWidget {
  const CellPosters({
    required this.releases,
    required this.now,
    required this.cellWidth,
    super.key,
  });

  final List<DatedRelease> releases;
  final DateTime now;
  final double cellWidth;

  @override
  Widget build(BuildContext context) {
    final shown = releases.take(monthCellPosterCap).toList();
    final more = releases.length - shown.length;
    final theme = Theme.of(context);
    final posterWidth = monthCellPosterWidth(cellWidth);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: monthPosterGap,
          runSpacing: monthPosterGap,
          children: [
            for (final release in shown)
              MonthPoster(release: release, now: now, width: posterWidth),
          ],
        ),
        if (more > 0)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              AppLocalizations.of(context).calendarMonthMore(more),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
      ],
    );
  }
}

class DayPosterStrip extends StatelessWidget {
  const DayPosterStrip({
    required this.releases,
    required this.now,
    required this.margin,
    super.key,
  });

  final List<DatedRelease> releases;
  final DateTime now;
  final double margin;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: margin, vertical: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final release in releases)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: MonthPoster(
                  release: release,
                  now: now,
                  width: monthStripPosterWidth,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
