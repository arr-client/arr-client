import 'dart:async';
import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../library/empty_next_steps.dart';
import 'agenda_guide.dart';
import 'calendar_data.dart';
import 'calendar_options_data.dart';
import 'calendar_page.dart';
import 'calendar_tiles.dart';
import 'guide_rows.dart';
import 'merge.dart';
import 'not_in_library_tiles.dart';
import 'today.dart';

const _nowAlignment = 0.2;
const _searchSteps = 80;

class AgendaView extends ConsumerStatefulWidget {
  const AgendaView({
    required this.today,
    required this.days,
    required this.onMore,
    required this.hidden,
    required this.onHiddenChanged,
    super.key,
  });

  final DateTime today;

  final int days;

  final VoidCallback onMore;

  final Set<String> hidden;
  final ValueChanged<Set<String>> onHiddenChanged;

  @override
  ConsumerState<AgendaView> createState() => _AgendaViewState();
}

class _AgendaViewState extends ConsumerState<AgendaView> {
  final _controller = ScrollController();
  final _nowKey = GlobalKey();
  final _dayKey = GlobalKey();
  final _noteKey = GlobalKey();

  var _noteShown = false;
  var _tonight = false;
  var _opened = false;
  var _moved = false;
  var _nowShown = false;
  var _dayShown = false;
  DateTime? _wantedDay;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AgendaView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(oldWidget.hidden, widget.hidden)) {
      _moved = false;
      _reveal(_nowKey);
    }
  }

  void _setTonight(bool value) {
    setState(() {
      _tonight = value;
      _moved = false;
    });
    _reveal(_nowKey);
  }

  void _showDay(DateTime day) {
    setState(() {
      _tonight = false;
      _wantedDay = day;
    });
    _reveal(_dayKey);
  }

  bool _isShown(GlobalKey key) => identical(key, _nowKey)
      ? _nowShown
      : identical(key, _noteKey)
      ? _noteShown
      : _dayShown;

  void _reveal(GlobalKey first, [int step = 0]) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final key = identical(first, _nowKey) && !_nowShown && _noteShown
          ? _noteKey
          : first;
      final target = key.currentContext;
      if (target != null) {
        _align(target, identical(key, _nowKey) ? _nowAlignment : 0);
        return;
      }
      if (!_isShown(key) || step >= _searchSteps) return;
      final position = _controller.position;
      if (step == 0) {
        position.jumpTo(position.minScrollExtent);
      } else if (position.pixels >= position.maxScrollExtent) {
        return;
      } else {
        position.jumpTo(
          math.min(
            position.pixels + position.viewportDimension * 0.8,
            position.maxScrollExtent,
          ),
        );
      }
      _reveal(first, step + 1);
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _align(BuildContext target, double alignment) {
    final render = target.findRenderObject();
    if (render == null || !render.attached) return;
    final viewport = RenderAbstractViewport.maybeOf(render);
    if (viewport == null) return;
    final position = _controller.position;
    final offset = viewport.getOffsetToReveal(render, alignment).offset;
    position.jumpTo(
      offset.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  bool _onScroll(UserScrollNotification notification) {
    if (notification.direction != ScrollDirection.idle) _moved = true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final today = widget.today;
    return NotificationListener<UserScrollNotification>(
      onNotification: _onScroll,
      child: CalendarPage<CalendarEvent>(
        provider: agendaEventsProvider(today),
        range: (from: today, to: addDays(today, widget.days)),
        hidden: widget.hidden,
        onHiddenChanged: widget.onHiddenChanged,
        controller: _controller,
        chips: [
          WrappingChip.choice(
            label: strings.calendarTonight,
            selected: _tonight,
            onSelected: _setTonight,
          ),
        ],
        builder: (content) {
          final byDay = releasesByDay(
            content.answers,
            options: content.options,
          );
          final tomorrow = addDays(today, 1);
          String heading(DateTime day) {
            final date = formatDay(context, day);
            if (!showRelativeDates(context)) return date;
            if (day == today) return strings.calendarTodayDate(date);
            if (day == tomorrow) return strings.calendarTomorrowDate(date);
            return date;
          }

          final listed = _tonight
              ? [today]
              : ({
                  today,
                  ...byDay.keys.where((day) => !day.isBefore(today)),
                  ...content.unlisted.keys,
                }.toList()..sort());
          _nowShown = false;
          _noteShown = false;
          _dayShown = false;
          final rows = <Widget>[];
          for (final day in listed) {
            final head = DayHeading(heading(day));
            final wanted = day == _wantedDay;
            if (wanted) _dayShown = true;
            rows.add(wanted ? KeyedSubtree(key: _dayKey, child: head) : head);
            if (day == today) {
              rows.addAll(_todayRows(content, byDay, strings));
              continue;
            }
            if (byDay[day] case final releases?) {
              for (final release in content.listed(releases)) {
                rows.add(
                  ReleaseTile(
                    release: release,
                    showService: content.several,
                    swipe: true,
                  ),
                );
              }
            }
            if (content.unlisted[day] case final extras?) {
              for (final release in extras) {
                rows.add(
                  NotInLibraryTile(
                    release: release,
                    showService: content.several,
                    swipe: true,
                  ),
                );
              }
            }
            if (byDay[day] == null && content.unlisted[day] == null) {
              rows.add(
                CalendarNote(
                  content.isComplete
                      ? strings.calendarNothingToday
                      : strings.calendarNothingKnown,
                ),
              );
            }
          }
          if (!_tonight &&
              content.isComplete &&
              !content.isReading &&
              listed.length == 1) {
            rows.add(_nothingLater(content, strings));
          }
          rows.add(
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Center(
                child: OutlinedButton(
                  onPressed: widget.onMore,
                  child: Text(strings.calendarShowLater),
                ),
              ),
            ),
          );
          _openOnNext(content);
          return rows;
        },
      ),
    );
  }

  void _openOnNext(CalendarContent<CalendarEvent> content) {
    if (_opened || _moved) return;
    if (_nowShown) {
      _opened = true;
      _reveal(_nowKey);
    } else if (content.isComplete) {
      _opened = true;
    }
  }

  List<Widget> _todayRows(
    CalendarContent<CalendarEvent> content,
    Map<DateTime, List<DatedRelease>> byDay,
    AppLocalizations strings,
  ) {
    final today = widget.today;
    final releases = content.listed(byDay[today] ?? const []);
    final extras = _tonight
        ? const <UnlistedRelease>[]
        : content.unlisted[today] ?? const <UnlistedRelease>[];
    final window = _tonight
        ? [
            for (final release in releases)
              if (isTonight(release.event, today)) release,
          ]
        : releases;
    if (window.isEmpty && extras.isEmpty) {
      return _tonight
          ? _nothingTonight(content, byDay, strings)
          : [
              CalendarNote(
                content.isComplete
                    ? strings.calendarNothingToday
                    : strings.calendarNothingKnown,
              ),
            ];
    }
    final guide = guideDay(window, content.now);
    final timed = guide.aired.isNotEmpty || guide.next.isNotEmpty;
    final grouped = timed && (guide.allDay.isNotEmpty || extras.isNotEmpty);
    Widget plain(DatedRelease release) => ReleaseTile(
      release: release,
      showService: content.several,
      swipe: true,
    );
    Widget onRail(DatedRelease release, {required bool dimmed}) => GuideRow(
      release: release,
      now: content.now,
      dimmed: dimmed,
      tile: plain(release),
    );
    if (timed) _nowShown = true;
    return [
      if (grouped) const AllDayHeading(),
      for (final release in guide.allDay) plain(release),
      for (final release in extras)
        NotInLibraryTile(
          release: release,
          showService: content.several,
          swipe: true,
        ),
      for (final release in guide.aired) onRail(release, dimmed: true),
      if (timed) NowLine(key: _nowKey, now: content.now),
      for (final release in guide.next) onRail(release, dimmed: false),
    ];
  }

  List<Widget> _nothingTonight(
    CalendarContent<CalendarEvent> content,
    Map<DateTime, List<DatedRelease>> byDay,
    AppLocalizations strings,
  ) {
    final next = nextBusyDay(widget.today, [
      ...byDay.keys,
      ...content.unlisted.keys,
    ]);
    _noteShown = true;
    return [
      KeyedSubtree(
        key: _noteKey,
        child: CalendarNote(strings.calendarNothingTonight),
      ),
      if (next != null)
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: screenMargin(MediaQuery.sizeOf(context).width),
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: () => _showDay(next),
              child: Text(
                strings.calendarTonightNextDay(formatMediumDay(context, next)),
                semanticsLabel: strings.calendarTonightNextDay(
                  formatDay(context, next),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _nothingLater(
    CalendarContent<CalendarEvent> content,
    AppLocalizations strings,
  ) => Padding(
    padding: EdgeInsets.all(screenMargin(MediaQuery.sizeOf(context).width)),
    child: EmptyStateBody(
      icon: Icons.calendar_month_outlined,
      message: strings.calendarNothingLater(widget.days - 1),
      actions: [
        if (!content.options.showNotInLibrary &&
            (ref
                    .watch(scopeProvider)
                    ?.providers(CapabilityKind.discovery)
                    .isNotEmpty ??
                false))
          EmptyAction(
            icon: Icons.add_circle_outline,
            label: strings.calendarShowNotInLibrary,
            onPressed: () => unawaited(
              ref
                  .read(calendarOptionsProvider.notifier)
                  .change(content.options.copyWith(showNotInLibrary: true)),
            ),
          ),
        ?discoverStep(context, ref.watch(scopeProvider), [
          for (final answer in content.answers) answer.instanceId,
        ]),
      ],
    ),
  );
}
