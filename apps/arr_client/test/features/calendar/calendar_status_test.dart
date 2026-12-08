library;

import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:arr_client/features/calendar/calendar_sheets.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'calendar_screen_test.dart' show noon;
import 'support.dart';

EpisodeSlot _slot({
  bool hasFile = false,
  bool downloading = false,
  bool monitored = true,
  int runtime = 60,
  Set<CalendarMarker> markers = const {},
  Set<int> tags = const {},
  int? series,
  bool daily = false,
}) => EpisodeSlot(
  hasFile: hasFile,
  downloading: downloading,
  monitored: monitored,
  runtime: Duration(minutes: runtime),
  markers: markers,
  tagIds: tags,
  seriesId: series,
  daily: daily,
);

void _episode(
  CalendarHarness calendar,
  String show,
  String number,
  DateTime at,
  EpisodeSlot slot, {
  required int id,
}) => calendar.release(
  'Shows',
  '$show - $number - Title',
  at.toUtc(),
  kind: CalendarDateKind.airDate,
  id: id,
  group: show,
  mediaKind: MediaKind.episode,
  slot: slot,
);

void _everyStatus(CalendarHarness calendar) {
  final now = noon;
  _episode(
    calendar,
    'Done',
    'S01E01',
    now.subtract(const Duration(hours: 5)),
    _slot(hasFile: true),
    id: 1,
  );
  _episode(
    calendar,
    'Coming',
    'S01E02',
    now.subtract(const Duration(hours: 4)),
    _slot(downloading: true),
    id: 2,
  );
  _episode(
    calendar,
    'Ignored',
    'S01E03',
    now.subtract(const Duration(hours: 3)),
    _slot(monitored: false),
    id: 3,
  );
  _episode(
    calendar,
    'Airing',
    'S01E04',
    now.subtract(const Duration(minutes: 10)),
    _slot(),
    id: 4,
  );
  _episode(
    calendar,
    'Absent',
    'S01E05',
    now.subtract(const Duration(hours: 2)),
    _slot(),
    id: 5,
  );
  _episode(
    calendar,
    'Later',
    'S01E06',
    now.add(const Duration(hours: 3)),
    _slot(),
    id: 6,
  );
}

Finder _badge(String word) =>
    find.byWidgetPredicate((w) => w is Tooltip && w.message == word);

Finder _tile(String show) => find.ancestor(
  of: find.textContaining(show),
  matching: find.byType(ListTile),
);

Finder _inTile(String show, Finder inside) =>
    find.descendant(of: _tile(show), matching: inside);

Future<void> _open(WidgetTester tester, String tooltip) async {
  await tester.tap(find.byTooltip(tooltip));
  await tester.pumpAndSettle();
}

void main() {
  group('the six states of an episode', () {
    testWidgets('each shows its icon, its word and its colour', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: noon,
        size: const Size(400, 1600),
      );
      _everyStatus(calendar);

      await calendar.pump(tester);

      final semantics = tester.ensureSemantics();
      const colours = ItemStateColors.light;
      for (final (show, word, icon, tone, written) in [
        ('Done', 'Downloaded', Icons.check_circle, colours.downloaded, false),
        (
          'Coming',
          'Downloading',
          Icons.downloading,
          colours.downloading,
          false,
        ),
        (
          'Ignored',
          'Unmonitored',
          Icons.bookmark_border,
          colours.unmonitored,
          true,
        ),
        ('Airing', 'On air now', Icons.live_tv, colours.onAir, true),
        ('Absent', 'Missing', Icons.error_outline, colours.missing, false),
        ('Later', 'Not yet aired', Icons.schedule, colours.unreleased, true),
      ]) {
        expect(
          _inTile(show, find.text(word)),
          written ? findsOneWidget : findsNothing,
          reason: show,
        );
        expect(_inTile(show, find.byIcon(icon)), findsWidgets, reason: show);
        expect(_inTile(show, _badge(word)), findsOneWidget, reason: show);
        expect(
          tester.getSemantics(_tile(show)).label,
          allOf(contains(word), contains('Thursday, November 26, 2026')),
          reason: show,
        );
        final tile = tester.widget<ListTile>(_tile(show));
        expect(tile.tileColor, tone.container, reason: show);
      }
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets('an episode in its slot is on air, not missing', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      _episode(
        calendar,
        'Airing',
        'S01E04',
        noon.subtract(const Duration(minutes: 59)),
        _slot(),
        id: 4,
      );
      _episode(
        calendar,
        'Over',
        'S01E05',
        noon.subtract(const Duration(minutes: 61)),
        _slot(),
        id: 5,
      );

      await calendar.pump(tester);

      expect(_inTile('Airing', find.text('On air now')), findsOneWidget);
      expect(_inTile('Over', _badge('Missing')), findsOneWidget);
      expect(_inTile('Over', find.text('Missing')), findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('the month counts the episodes on air', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      _everyStatus(calendar);

      await calendar.pump(tester, tab: CalendarTab.month);

      expect(find.textContaining('1 on air now'), findsWidgets);
      await calendar.stop(tester);
    });

    testWidgets('the legend explains each state and each marker', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      await calendar.pump(tester);

      await _open(tester, 'Legend');

      for (final word in [
        'Downloaded',
        'Downloading',
        'Unmonitored',
        'On air now',
        'Missing',
        'Not yet aired',
        'Series premiere',
        'Season premiere',
        'Midseason finale',
        'Season finale',
        'Series finale',
        'Special',
        'Cutoff not met',
        'Missing absolute number',
        'Scene numbering not verified',
      ]) {
        expect(
          find.descendant(
            of: find.byType(CalendarLegend),
            matching: find.text(word),
          ),
          findsOneWidget,
          reason: word,
        );
      }
      expect(
        find.text('The episode has aired and has no file.'),
        findsOneWidget,
      );
      await calendar.stop(tester);
    });
  });

  group('the markers', () {
    testWidgets('each shows its icon and its word, and is read aloud', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: noon);
      _episode(
        calendar,
        'Finale',
        'S02E10',
        noon.add(const Duration(hours: 2)),
        _slot(
          markers: {
            CalendarMarker.seasonFinale,
            CalendarMarker.cutoffNotMet,
            CalendarMarker.special,
          },
        ),
        id: 1,
      );

      await calendar.pump(tester);

      for (final word in ['Season finale', 'Cutoff not met', 'Special']) {
        expect(_inTile('Finale', find.text(word)), findsOneWidget);
      }
      expect(
        _inTile('Finale', find.byIcon(Icons.stop_circle_outlined)),
        findsOne,
      );
      final label = tester.getSemantics(_tile('Finale')).label;
      expect(label, contains('Finale - S02E10 - Title'));
      expect(label, contains('Not yet aired'));
      expect(label, contains('Season finale'));
      expect(label, contains('Cutoff not met'));
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets('the week guide shows them in the cell', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      _episode(
        calendar,
        'Pilot',
        'S01E01',
        noon.add(const Duration(hours: 2)),
        _slot(markers: {CalendarMarker.seriesPremiere}),
        id: 1,
      );

      await calendar.pump(tester, tab: CalendarTab.week);

      expect(find.text('Series premiere'), findsOneWidget);
      expect(find.byIcon(Icons.play_circle), findsOneWidget);
      await calendar.stop(tester);
    });
  });

  group('the options', () {
    testWidgets('unmonitored episodes are asked for only when chosen, and '
        'the choice is kept for the profile', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      await calendar.pump(tester);
      final server = calendar.server('Shows');
      expect(server.unmonitoredAsked, everyElement(isFalse));

      await _open(tester, 'Calendar options');
      await tester.tap(find.text('Show unmonitored episodes'));
      await tester.pumpAndSettle();

      expect(server.unmonitoredAsked.last, isTrue);
      final profile = await calendar.app.activeProfile;
      final saved = await calendar.app.services.preferences.calendarOptions(
        profile,
      );
      expect(saved.showUnmonitored, isTrue);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await calendar.pump(tester);
      expect(server.unmonitoredAsked.last, isTrue);
      await calendar.stop(tester);
    });

    testWidgets('several episodes of one show on a day become one entry', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      for (final (id, number) in [
        (1, 'S01E01'),
        (2, 'S01E02'),
        (3, 'S01E03'),
      ]) {
        _episode(
          calendar,
          'Binge',
          number,
          noon.add(Duration(hours: id)),
          _slot(series: 7),
          id: id,
        );
      }
      _episode(
        calendar,
        'Other',
        'S05E01',
        noon.add(const Duration(hours: 4)),
        _slot(series: 8),
        id: 4,
      );
      await calendar.pump(tester);
      expect(find.textContaining('Binge - S01E0'), findsNWidgets(3));

      await _open(tester, 'Calendar options');
      await tester.tap(find.text('Collapse episodes of one show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Binge - S01E0'), findsNothing);
      expect(find.textContaining('3 episodes'), findsOneWidget);
      expect(find.textContaining('Other - S05E01'), findsOneWidget);

      await tester.tap(find.textContaining('3 episodes'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Binge - S01E0'), findsNWidgets(3));
      await calendar.stop(tester);
    });

    testWidgets('episode information can be left out', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      _episode(calendar, 'Show', 'S01E01', noon, _slot(), id: 1);
      await calendar.pump(tester);
      expect(find.text('Show - S01E01 - Title'), findsOneWidget);

      await _open(tester, 'Calendar options');
      await tester.tap(find.text('Show episode information'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('Show - S01E01 - Title'), findsNothing);
      expect(find.text('Show'), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('premieres only hides the other episodes', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      _episode(
        calendar,
        'First',
        'S01E01',
        noon,
        _slot(markers: {CalendarMarker.seriesPremiere}),
        id: 1,
      );
      _episode(
        calendar,
        'First',
        'S02E01',
        noon.add(const Duration(hours: 1)),
        _slot(markers: {CalendarMarker.seasonPremiere}),
        id: 2,
      );
      _episode(calendar, 'Second', 'S01E02', noon, _slot(), id: 3);

      await calendar.pump(tester);
      await _open(tester, 'Calendar options');
      await tester.tap(find.text('Premieres only'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.textContaining('First - S01E01'), findsOneWidget);
      expect(find.textContaining('First - S02E01'), findsOneWidget);
      expect(find.textContaining('Second'), findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('a tag filter keeps the shows with the tag', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      final server = calendar.server('Shows')
        ..kind = MediaKind.series
        ..options.addAll(const [
          ServerOption(kind: ServerOptionKind.tag, id: 1, label: 'anime'),
          ServerOption(kind: ServerOptionKind.tag, id: 2, label: 'kids'),
        ]);
      expect(server.options, hasLength(2));
      _episode(calendar, 'Cartoon', 'S01E01', noon, _slot(tags: {1}), id: 1);
      _episode(calendar, 'Drama', 'S01E01', noon, _slot(tags: {2}), id: 2);
      _episode(calendar, 'Plain', 'S01E01', noon, _slot(), id: 3);
      await calendar.pump(tester);
      expect(find.textContaining('Plain'), findsOneWidget);

      await _open(tester, 'Calendar options');
      await tester.tap(find.widgetWithText(FilterChip, 'anime'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Cartoon'), findsOneWidget);
      expect(find.textContaining('Drama'), findsNothing);
      expect(find.textContaining('Plain'), findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('showing unmonitored movies adds them to the list and hiding '
        'them takes them away', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      calendar.release('Films', 'Kept', noon, id: 1);
      calendar.release(
        'Films',
        'Ignored',
        noon,
        id: 2,
        state: ItemState.unmonitored,
        onlyWhenUnmonitored: true,
      );
      await calendar.pump(tester);
      expect(find.textContaining('Kept'), findsOneWidget);
      expect(find.textContaining('Ignored'), findsNothing);

      await _open(tester, 'Calendar options');
      await tester.tap(find.text('Show unmonitored episodes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Kept'), findsOneWidget);
      expect(find.textContaining('Ignored'), findsOneWidget);
      expect(calendar.server('Films').unmonitoredAsked.last, isTrue);

      await _open(tester, 'Calendar options');
      await tester.tap(find.text('Show unmonitored episodes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Kept'), findsOneWidget);
      expect(find.textContaining('Ignored'), findsNothing);
      expect(calendar.server('Films').unmonitoredAsked.last, isFalse);
      await calendar.stop(tester);
    });

    testWidgets('a tag filter keeps the movies with the tag', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      calendar.server('Films').options.addAll(const [
        ServerOption(kind: ServerOptionKind.tag, id: 1, label: 'family'),
        ServerOption(kind: ServerOptionKind.tag, id: 2, label: 'horror'),
      ]);
      calendar
        ..release('Films', 'Cartoon', noon, id: 1, tags: {1})
        ..release('Films', 'Scary', noon, id: 2, tags: {2})
        ..release('Films', 'Plain', noon, id: 3, tags: {})
        ..release('Shows', 'Other', noon, id: 4);
      await calendar.pump(tester);
      expect(find.textContaining('Plain'), findsOneWidget);

      await _open(tester, 'Calendar options');
      await tester.tap(find.widgetWithText(FilterChip, 'family'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Cartoon'), findsOneWidget);
      expect(find.textContaining('Scary'), findsNothing);
      expect(find.textContaining('Plain'), findsNothing);
      expect(find.textContaining('Other'), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('reset puts the options back', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      await calendar.pump(tester);
      await _open(tester, 'Calendar options');
      await tester.tap(find.text('Premieres only'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();

      final profile = await calendar.app.activeProfile;
      expect(
        await calendar.app.services.preferences.calendarOptions(profile),
        const CalendarOptions(),
      );
      await calendar.stop(tester);
    });
  });

  group('a daily show in the week', () {
    testWidgets('is one wide cell, which opens into its days', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      for (var day = 0; day < 5; day++) {
        _episode(
          calendar,
          'Late Night',
          '2026-11-2$day',
          DateTime(2026, 11, 23 + day, 22),
          _slot(daily: true, hasFile: day < 3, series: 9),
          id: day + 1,
        );
      }

      await calendar.pump(tester, tab: CalendarTab.week);

      expect(find.text('Daily, 5 episodes'), findsOneWidget);
      expect(find.text('3 Downloaded'), findsOneWidget);
      expect(find.text('2 Not yet aired'), findsOneWidget);

      await tester.tap(find.text('Daily, 5 episodes'));
      await tester.pumpAndSettle();

      expect(find.text('Daily, 5 episodes'), findsNothing);
      expect(find.textContaining('2026-11-2'), findsNWidgets(5));
      await calendar.stop(tester);
    });

    testWidgets('a collapsed cell of one day opens the series, not the first '
        'episode', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: noon,
        size: const Size(1200, 800),
      );
      calendar.server('Shows')
        ..kind = MediaKind.series
        ..hasDetails = true;
      for (var i = 0; i < 2; i++) {
        _episode(
          calendar,
          'Twice',
          'S01E0$i',
          DateTime(2026, 11, 24, 20 + i),
          _slot(series: 9),
          id: i + 1,
        );
      }
      await calendar.pump(tester, tab: CalendarTab.week);
      await _open(tester, 'Calendar options');
      await tester.tap(find.text('Collapse episodes of one show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('2 episodes'));
      await tester.pumpAndSettle();

      expect(find.text('details of 9'), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('a collapsed cell with no series id opens nothing', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: noon,
        size: const Size(1200, 800),
      );
      calendar.server('Shows')
        ..kind = MediaKind.series
        ..hasDetails = true;
      for (var i = 0; i < 2; i++) {
        _episode(
          calendar,
          'Twice',
          'S01E0$i',
          DateTime(2026, 11, 24, 20 + i),
          _slot(),
          id: i + 1,
        );
      }
      await calendar.pump(tester, tab: CalendarTab.week);
      await _open(tester, 'Calendar options');
      await tester.tap(find.text('Collapse episodes of one show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('2 episodes'));
      await tester.pumpAndSettle();

      expect(find.textContaining('details of'), findsNothing);
      expect(find.textContaining('2 episodes'), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('a show that is not daily keeps a cell for each day', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      for (var day = 0; day < 3; day++) {
        _episode(
          calendar,
          'Weekly',
          'S01E0$day',
          DateTime(2026, 11, 23 + day, 22),
          _slot(series: 9),
          id: day + 1,
        );
      }

      await calendar.pump(tester, tab: CalendarTab.week);

      expect(find.textContaining('Daily'), findsNothing);
      expect(find.textContaining('S01E0'), findsNWidgets(3));
      await calendar.stop(tester);
    });
  });

  group('accessibility', () {
    for (final view in CalendarTab.values.take(3)) {
      for (final (scale, trueBlack) in [
        (1.0, false),
        (2.0, false),
        (2.0, true),
      ]) {
        testWidgets('the ${view.name} with every state and marker at '
            '${scale * 100}%${trueBlack ? ' on true black' : ''}', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final calendar = await CalendarHarness.start(
            tester,
            now: noon,
            size: const Size(320, 640),
          );
          _everyStatus(calendar);
          _episode(
            calendar,
            'Marked',
            'S01E01',
            noon.add(const Duration(hours: 5)),
            _slot(markers: Set.of(CalendarMarker.values)),
            id: 20,
          );

          await calendar.pump(
            tester,
            tab: view,
            textScale: scale,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await calendar.stop(tester);
        });
      }
    }

    for (final (scale, trueBlack) in [
      (1.0, false),
      (2.0, false),
      (2.0, true),
    ]) {
      for (final sheet in ['Legend', 'Calendar options']) {
        testWidgets('the $sheet sheet at ${scale * 100}%'
            '${trueBlack ? ' on true black' : ''}', (tester) async {
          final semantics = tester.ensureSemantics();
          final calendar = await CalendarHarness.start(
            tester,
            now: noon,
            size: const Size(320, 640),
          );
          calendar.server('Shows')
            ..kind = MediaKind.series
            ..options.addAll(const [
              ServerOption(kind: ServerOptionKind.tag, id: 1, label: 'anime'),
              ServerOption(kind: ServerOptionKind.tag, id: 2, label: 'kids'),
              ServerOption(
                kind: ServerOptionKind.tag,
                id: 3,
                label: 'films the whole family likes to watch',
              ),
            ]);
          await calendar.pump(tester, textScale: scale, trueBlack: trueBlack);
          await _open(tester, sheet);

          expect(tester.takeException(), isNull);
          if (sheet == 'Calendar options') {
            final long = find.widgetWithText(
              FilterChip,
              'films the whole family likes to watch',
            );
            await tester.ensureVisible(long);
            await tester.pumpAndSettle();
            await tester.tap(long);
            await tester.pumpAndSettle();
            expectChipLabelsFit([
              'anime',
              'films the whole family likes to watch',
            ]);
          }
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await calendar.stop(tester);
        });
      }
    }
  });
}
