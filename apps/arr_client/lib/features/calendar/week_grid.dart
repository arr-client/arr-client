import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../library/state_appearance.dart';
import 'calendar_tiles.dart';
import 'marker_state.dart';
import 'merge.dart';

/// One row of the guide: what the releases of a week belong to, and which of
/// them fall on each day of the week.
class GuideRow {
  GuideRow(this.name, this.service);

  final String name;
  final String service;

  /// By the day's index in the week.
  final days = <int, List<DatedRelease>>{};
}

/// The rows of the guide for the week from [from]: one for each show, or for
/// each item that stands alone, in order of name.
List<GuideRow> guideRows(
  Map<DateTime, List<DatedRelease>> byDay,
  DateTime from,
) {
  final rows = <(String, String), GuideRow>{};
  for (var i = 0; i < 7; i++) {
    final day = DateTime(from.year, from.month, from.day + i);
    for (final release in byDay[day] ?? <DatedRelease>[]) {
      final event = release.event;
      final key = (event.itemRef.instanceId, event.groupTitle ?? event.title);
      final row = rows.putIfAbsent(
        key,
        () => GuideRow(event.groupTitle ?? event.title, release.service),
      );
      (row.days[i] ??= []).add(release);
    }
  }
  return rows.values.toList()..sort((a, b) {
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.service.compareTo(b.service);
  });
}

/// A TV guide of a week: a row for each show and a column for each day. Its
/// header of days stays at the top while the rows scroll, and the names stay
/// at the side while the days scroll.
class WeekGrid extends StatefulWidget {
  const WeekGrid({
    required this.from,
    required this.today,
    required this.rows,
    required this.showService,
    super.key,
  });

  /// The first day of the week.
  final DateTime from;
  final DateTime today;
  final List<GuideRow> rows;
  final bool showService;

  @override
  State<WeekGrid> createState() => _WeekGridState();
}

class _WeekGridState extends State<WeekGrid> {
  static const _fewRows = 12;

  final _horizontal = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    final scale = media.textScaler.scale(1);
    final margin = screenMargin(media.size.width);
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(widget.from.year, widget.from.month, widget.from.day + i),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        // Names take what they need, but not so much at large text that no day
        // fits beside them.
        final double nameWidth = math.min<double>(
          math.max(104.0, 104.0 * scale),
          available * 0.4,
        );
        final double dayWidth = math.max<double>(
          96 * math.min(scale, 1.5),
          (available - nameWidth) / 7,
        );
        final width = nameWidth + 7 * dayWidth;
        final header = _Header(
          days: days,
          today: widget.today,
          nameWidth: nameWidth,
          dayWidth: dayWidth,
          scroll: _horizontal,
        );
        Widget row(int index) => _GuideRowView(
          row: widget.rows[index],
          days: days,
          today: widget.today,
          nameWidth: nameWidth,
          dayWidth: dayWidth,
          scroll: _horizontal,
          showService: widget.showService,
        );
        // A few rows are as tall as they are. Many scroll under the header,
        // which stays, in a window of no more than most of a screen.
        final scrolls = widget.rows.length > _fewRows;
        final body = scrolls
            ? Expanded(
                child: ListView.builder(
                  itemCount: widget.rows.length,
                  itemBuilder: (context, index) => row(index),
                ),
              )
            : Column(
                children: [for (var i = 0; i < widget.rows.length; i++) row(i)],
              );
        final grid = SingleChildScrollView(
          controller: _horizontal,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: margin / 2),
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: scrolls ? MainAxisSize.max : MainAxisSize.min,
              children: [header, body],
            ),
          ),
        );
        return Semantics(
          container: true,
          explicitChildNodes: true,
          label: strings.calendarGuideLabel,
          child: scrolls
              ? SizedBox(
                  height: math.max(320.0, media.size.height * 0.6),
                  child: grid,
                )
              : grid,
        );
      },
    );
  }
}

/// Holds [child] at the leading edge of what is shown while the grid scrolls
/// sideways, over the cells that pass under it.
class _Sticky extends StatelessWidget {
  const _Sticky({required this.scroll, required this.child});

  final ScrollController scroll;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: scroll,
      child: child,
      builder: (context, child) {
        final offset = scroll.hasClients ? scroll.offset : 0.0;
        return Transform.translate(
          offset: Offset(rtl ? -offset : offset, 0),
          child: child,
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.days,
    required this.today,
    required this.nameWidth,
    required this.dayWidth,
    required this.scroll,
  });

  final List<DateTime> days;
  final DateTime today;
  final double nameWidth;
  final double dayWidth;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget corner() => Container(
      width: nameWidth,
      color: colors.surface,
      padding: const EdgeInsets.all(8),
      alignment: AlignmentDirectional.centerStart,
      child: Text(strings.calendarGuideShow, style: theme.textTheme.labelLarge),
    );
    return Material(
      color: colors.surfaceContainerLow,
      child: IntrinsicHeight(
        child: Stack(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainState: true,
                  maintainAnimation: true,
                  child: ExcludeSemantics(child: corner()),
                ),
                for (final day in days)
                  Semantics(
                    header: true,
                    label: [
                      formatDay(context, day),
                      if (day == today) strings.calendarToday,
                    ].join(', '),
                    excludeSemantics: true,
                    child: Container(
                      width: dayWidth,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        // The marker of now: a bar over today's column, which
                        // its word and its bold type back up.
                        border: day == today
                            ? Border(
                                top: BorderSide(
                                  color: colors.primary,
                                  width: 4,
                                ),
                              )
                            : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            material.formatMediumDate(day),
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: day == today ? FontWeight.bold : null,
                            ),
                          ),
                          if (day == today)
                            Text(
                              strings.calendarToday,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: nameWidth,
              child: _Sticky(scroll: scroll, child: corner()),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuideRowView extends StatelessWidget {
  const _GuideRowView({
    required this.row,
    required this.days,
    required this.today,
    required this.nameWidth,
    required this.dayWidth,
    required this.scroll,
    required this.showService,
  });

  final GuideRow row;
  final List<DateTime> days;
  final DateTime today;
  final double nameWidth;
  final double dayWidth;
  final ScrollController scroll;
  final bool showService;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget name() => Container(
      width: nameWidth,
      color: colors.surface,
      padding: const EdgeInsets.all(8),
      alignment: AlignmentDirectional.centerStart,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(row.name, style: theme.textTheme.titleSmall),
          if (showService) Text(row.service, style: theme.textTheme.labelSmall),
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: IntrinsicHeight(
        child: Stack(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainState: true,
                  maintainAnimation: true,
                  child: ExcludeSemantics(child: name()),
                ),
                for (var i = 0; i < days.length; i++)
                  Container(
                    width: dayWidth,
                    color: days[i] == today
                        ? colors.primaryContainer.withValues(alpha: 0.35)
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final release in row.days[i] ?? <DatedRelease>[])
                          GuideCell(release: release),
                      ],
                    ),
                  ),
              ],
            ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: nameWidth,
              child: _Sticky(scroll: scroll, child: name()),
            ),
          ],
        ),
      ),
    );
  }
}

/// One release in the guide: its number and title and its state, which opens
/// the item.
class GuideCell extends ConsumerWidget {
  const GuideCell({required this.release, super.key});

  final DatedRelease release;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final event = release.event;
    final marker = MarkerState.of(event.state);
    final color = marker.color(theme);
    final scaler = MediaQuery.textScalerOf(context);
    final detail = [
      if (event.dateKind == CalendarDateKind.airDate)
        formatTime(context, event.date),
      event.state.label(strings),
    ].join(' · ');
    return Semantics(
      button: true,
      label: '${event.title}, $detail',
      excludeSemantics: true,
      onTap: () => openItem(context, ref, event.itemRef, event.title),
      child: InkWell(
        onTap: () => openItem(context, ref, event.itemRef, event.title),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: BorderDirectional(
                start: BorderSide(color: color, width: 4),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 4, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    guideCellTitle(strings, event),
                    style: theme.textTheme.bodySmall,
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          marker.icon,
                          size: scaler.scale(12),
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(detail, style: theme.textTheme.labelSmall),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What a cell says of its release beyond the name of its row: an episode's
/// number and title, or the kind of date of a film.
String guideCellTitle(AppLocalizations strings, CalendarEvent event) {
  final group = event.groupTitle;
  if (group != null && event.title.startsWith('$group - ')) {
    return event.title.substring(group.length + 3);
  }
  return releaseKindLabel(strings, event.dateKind) ?? event.title;
}
