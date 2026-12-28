library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'calendar_look.dart';
import 'calendar_tiles.dart';
import 'merge.dart';

const guideRailWidth = 76.0;
const guideStackedFrom = 1.3;
const guideDimmedOpacity = 0.88;

StateTone guideTone(BuildContext context, DatedRelease release, DateTime now) {
  final event = release.event;
  if (event.slot == null) {
    return ItemStateColors.ofContext(context).of(event.state);
  }
  if (release.members.length > 1) {
    return statusCounts(release.members, now).keys.first.tone(context);
  }
  return event.status(now)!.tone(context);
}

class GuideRow extends StatelessWidget {
  const GuideRow({
    required this.release,
    required this.now,
    required this.dimmed,
    required this.tile,
    super.key,
  });

  final DatedRelease release;

  final DateTime now;

  final bool dimmed;

  final Widget tile;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final stacked = scale > guideStackedFrom;
    final rail = _TimeRail(
      time: formatTime(context, release.event.date),
      tone: guideTone(context, release, now),
      dimmed: dimmed,
    );
    final row = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8, top: 8),
                child: rail,
              ),
              tile,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: guideRailWidth * scale,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 8,
                    end: 4,
                    top: 14,
                  ),
                  child: rail,
                ),
              ),
              Expanded(child: tile),
            ],
          );
    return dimmed ? Opacity(opacity: guideDimmedOpacity, child: row) : row;
  }
}

class _TimeRail extends StatelessWidget {
  const _TimeRail({
    required this.time,
    required this.tone,
    required this.dimmed,
  });

  final String time;

  final StateTone tone;

  final bool dimmed;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: tone.container,
        border: Border.all(
          color: dimmed ? tone.container : tone.accent,
          width: 2,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          time,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: tone.onContainer,
            fontWeight: dimmed ? FontWeight.normal : FontWeight.bold,
          ),
        ),
      ),
    ),
  );
}

class NowLine extends StatelessWidget {
  const NowLine({required this.now, super.key});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final accent = theme.colorScheme.primary;
    return Semantics(
      container: true,
      label: strings.calendarNowAt(formatTime(context, now)),
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  child: Text(
                    strings.calendarNow,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              Expanded(child: Container(height: 2, color: accent)),
            ],
          ),
        ),
      ),
    );
  }
}

class AllDayHeading extends StatelessWidget {
  const AllDayHeading({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          screenMargin(MediaQuery.sizeOf(context).width),
          8,
          screenMargin(MediaQuery.sizeOf(context).width),
          0,
        ),
        child: Text(
          AppLocalizations.of(context).calendarAllDay,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
