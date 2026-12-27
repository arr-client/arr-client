import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../artwork/row_thumbnail.dart';
import '../library/state_appearance.dart';
import 'calendar_look.dart';
import 'calendar_search.dart';
import 'calendar_tiles.dart';
import 'marker_state.dart';
import 'merge.dart';
import 'not_in_library_tiles.dart';
import 'today.dart';

class GuideRow {
  GuideRow(this.name, this.service, this.instanceId);

  final String name;
  final String service;
  final String instanceId;
  List<MediaImage> images = const [];

  bool get hasPicture => images.any(isPicture);

  static bool isPicture(MediaImage image) =>
      image.type == MediaImageType.poster || image.type == MediaImageType.cover;

  final days = <int, List<DatedRelease>>{};

  final unlisted = <int, List<UnlistedRelease>>{};

  bool get isDaily {
    final all = [for (final cell in days.values) ...cell];
    return days.length > 1 &&
        all.every((release) => release.event.slot?.daily ?? false);
  }

  List<DatedRelease> get every => [
    for (final index in days.keys.toList()..sort()) ...days[index]!,
  ];
}

List<GuideRow> guideRows(
  Map<DateTime, List<DatedRelease>> byDay,
  DateTime from, {
  Map<DateTime, List<UnlistedRelease>> unlisted = const {},
}) {
  final rows = <(String, String), GuideRow>{};
  for (var i = 0; i < 7; i++) {
    final day = DateTime(from.year, from.month, from.day + i);
    for (final release in unlisted[day] ?? <UnlistedRelease>[]) {
      final row = rows.putIfAbsent(
        (release.instanceId, release.title.title),
        () =>
            GuideRow(release.title.title, release.service, release.instanceId),
      );
      if (!row.hasPicture && release.title.poster != null) {
        row.images = [release.title.poster!];
      }
      (row.unlisted[i] ??= []).add(release);
    }
    for (final release in byDay[day] ?? <DatedRelease>[]) {
      final event = release.event;
      final key = (event.itemRef.instanceId, event.groupTitle ?? event.title);
      final row = rows.putIfAbsent(
        key,
        () => GuideRow(
          event.groupTitle ?? event.title,
          release.service,
          event.itemRef.instanceId,
        ),
      );
      if (!row.hasPicture && event.images.any(GuideRow.isPicture)) {
        row.images = event.images;
      }
      (row.days[i] ??= []).add(release);
    }
  }
  return rows.values.toList()..sort((a, b) {
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.service.compareTo(b.service);
  });
}

class WeekGrid extends StatefulWidget {
  const WeekGrid({
    required this.from,
    required this.today,
    required this.rows,
    required this.showService,
    this.collapse = false,
    super.key,
  });

  final DateTime from;
  final DateTime today;
  final List<GuideRow> rows;
  final bool showService;
  final bool collapse;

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
          key: ValueKey((widget.rows[index].service, widget.rows[index].name)),
          collapse: widget.collapse,
          row: widget.rows[index],
          days: days,
          today: widget.today,
          nameWidth: nameWidth,
          dayWidth: dayWidth,
          scroll: _horizontal,
          showService: widget.showService,
        );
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
                            formatMediumDay(context, day),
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

class _GuideRowView extends StatefulWidget {
  const _GuideRowView({
    required this.collapse,
    required this.row,
    required this.days,
    required this.today,
    required this.nameWidth,
    required this.dayWidth,
    required this.scroll,
    required this.showService,
    super.key,
  });

  final bool collapse;
  final GuideRow row;
  final List<DateTime> days;
  final DateTime today;
  final double nameWidth;
  final double dayWidth;
  final ScrollController scroll;
  final bool showService;

  @override
  State<_GuideRowView> createState() => _GuideRowViewState();
}

class _GuideRowViewState extends State<_GuideRowView> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final days = widget.days;
    final today = widget.today;
    final nameWidth = widget.nameWidth;
    final dayWidth = widget.dayWidth;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = AppLocalizations.of(context);
    final daily = row.isDaily;
    final together = daily && !_expanded;
    Widget name({bool sizing = false}) {
      final label = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: sizing
                  ? const SizedBox(
                      width: GuidePoster.width,
                      height: GuidePoster.width * 1.5,
                    )
                  : GuidePoster(row: row),
            ),
          ),
          Text(row.name, style: theme.textTheme.titleSmall),
          if (widget.showService)
            Text(row.service, style: theme.textTheme.labelSmall),
        ],
      );
      return Container(
        width: nameWidth,
        color: colors.surface,
        alignment: AlignmentDirectional.centerStart,
        child: daily
            ? Semantics(
                button: true,
                onTapHint: _expanded
                    ? strings.calendarCollapsedHide
                    : strings.calendarCollapsedShow,
                child: InkWell(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: label,
                      ),
                    ),
                  ),
                ),
              )
            : Padding(padding: const EdgeInsets.all(8), child: label),
      );
    }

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
                  child: ExcludeSemantics(child: name(sizing: true)),
                ),
                if (together)
                  SizedBox(
                    width: dayWidth * days.length,
                    child: DailyCell(
                      releases: row.every,
                      onTap: () => setState(() => _expanded = true),
                    ),
                  )
                else
                  for (var i = 0; i < days.length; i++)
                    Container(
                      width: dayWidth,
                      color: days[i] == today
                          ? colors.primaryContainer.withValues(alpha: 0.35)
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final release
                              in widget.collapse
                                  ? collapsedReleases(row.days[i] ?? [])
                                  : row.days[i] ?? <DatedRelease>[])
                            GuideCell(release: release),
                          for (final release
                              in row.unlisted[i] ?? <UnlistedRelease>[])
                            NotInLibraryCell(release: release),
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
              child: _Sticky(scroll: widget.scroll, child: name()),
            ),
          ],
        ),
      ),
    );
  }
}

class GuidePoster extends StatelessWidget {
  const GuidePoster({required this.row, super.key});

  final GuideRow row;

  static const width = 32.0;

  @override
  Widget build(BuildContext context) => PosterThumbnail(
    instanceId: row.instanceId,
    kind: MediaKind.series,
    images: row.images,
    title: row.name,
    width: width,
  );
}

class GuideCell extends ConsumerWidget {
  const GuideCell({required this.release, super.key});

  final DatedRelease release;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final event = release.event;
    final now = ref.watch(nowProvider);
    final scaler = MediaQuery.textScalerOf(context);
    final collapsed = release.members.length > 1;
    final counts = statusCounts(release.members, now);
    final CalendarStatus? status = collapsed && counts.isNotEmpty
        ? counts.keys.first
        : event.status(now);
    final MarkerState marker = MarkerState.ofEvent(event, now);
    final color = status?.tone(context).accent ?? marker.color(context);
    final icon = status?.icon ?? marker.icon;
    final word = collapsed
        ? [
            for (final MapEntry(:key, :value) in counts.entries)
              strings.calendarStatusCount(value, key.label(strings)),
          ].join(', ')
        : status?.label(strings) ?? event.state.label(strings);
    final detail = [
      if (!collapsed && event.dateKind == CalendarDateKind.airDate)
        formatTime(context, event.date),
      word,
    ].join(' · ');
    final markers = orderedMarkers({
      for (final member in release.members) ...?member.slot?.markers,
    });
    final title = collapsed
        ? strings.calendarEpisodeCount(release.members.length)
        : guideCellTitle(strings, event);
    final markerWords = [for (final m in markers) m.label(strings)];
    final seriesId = event.slot?.seriesId;
    final VoidCallback? open = !collapsed
        ? () => openItem(context, ref, event.itemRef, event.title)
        : seriesId == null
        ? null
        : () => openItem(
            context,
            ref,
            ItemRef(
              instanceId: event.itemRef.instanceId,
              kind: MediaKind.series,
              remoteId: seriesId,
            ),
            event.groupTitle ?? event.title,
          );
    final search = collapsed
        ? ReleaseSearch.none
        : ReleaseSearch.of(context, ref, event, now);
    return Semantics(
      button: open != null,
      customSemanticsActions: search.actions,
      onLongPressHint: search.offered ? strings.calendarSearchMenuHint : null,
      onLongPress: search.onLongPress,
      label: [
        '$title, $detail',
        if (markerWords.isNotEmpty)
          strings.calendarMarkersLabel(markerWords.join(', ')),
      ].join('. '),
      excludeSemantics: true,
      onTap: open,
      child: InkWell(
        onTap: open,
        onLongPress: search.onLongPress,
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
                  Text(title, style: theme.textTheme.bodySmall),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(icon, size: scaler.scale(12), color: color),
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(detail, style: theme.textTheme.labelSmall),
                      ),
                    ],
                  ),
                  for (final marker in markers)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            marker.icon,
                            size: scaler.scale(12),
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            marker.label(strings),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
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

class DailyCell extends ConsumerWidget {
  const DailyCell({required this.releases, required this.onTap, super.key});

  final List<DatedRelease> releases;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final now = ref.watch(nowProvider);
    final counts = statusCounts([for (final r in releases) r.event], now);
    final total = counts.values.fold(0, (sum, count) => sum + count);
    final title = strings.calendarDailyCell(total);
    final words = [
      for (final MapEntry(:key, :value) in counts.entries)
        strings.calendarStatusCount(value, key.label(strings)),
    ].join(', ');
    return Semantics(
      button: true,
      label: '$title, $words',
      onTapHint: strings.calendarCollapsedShow,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 8,
                      child: Row(
                        children: [
                          for (final MapEntry(:key, :value) in counts.entries)
                            Expanded(
                              flex: value,
                              child: ColoredBox(
                                color: key.tone(context).accent,
                                child: const SizedBox.expand(),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final MapEntry(:key, :value) in counts.entries)
                      StatusChip(key, count: value),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String guideCellTitle(AppLocalizations strings, CalendarEvent event) {
  final group = event.groupTitle;
  if (group != null && event.title.startsWith('$group - ')) {
    return event.title.substring(group.length + 3);
  }
  return releaseKindLabel(strings, event.dateKind) ?? event.title;
}
