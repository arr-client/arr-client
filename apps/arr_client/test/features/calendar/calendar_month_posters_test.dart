library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:arr_client/features/calendar/month_grid.dart';
import 'package:arr_client/features/calendar/month_posters.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

DateTime _at(int day, int hour, [int month = 11]) =>
    DateTime(2026, month, day, hour).toUtc();

void _seed(
  CalendarHarness calendar,
  int day,
  int count, {
  int month = 11,
  ItemState state = ItemState.missing,
  bool pictures = true,
  int firstId = 1,
  MediaKind mediaKind = MediaKind.movie,
}) {
  for (var i = 0; i < count; i++) {
    calendar.release(
      'Films',
      'Film $day-$i',
      mediaKind: mediaKind,
      _at(day, 20 - i, month),
      id: firstId + i,
      state: state,
      images: pictures ? _poster('film-$day-$i') : const [],
    );
  }
}

Future<CalendarHarness> _open(
  WidgetTester tester, {
  Size size = const Size(1000, 900),
  void Function(CalendarHarness calendar)? seed,
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  TextDirection? direction,
  CalendarTab tab = CalendarTab.month,
  bool settle = true,
  DateTime? now,
}) async {
  final calendar = await CalendarHarness.start(
    tester,
    now: now ?? _noon,
    size: size,
  );
  seed?.call(calendar);
  if (!artwork) {
    await calendar.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await calendar.pump(
    tester,
    tab: tab,
    textScale: textScale,
    trueBlack: trueBlack,
    direction: direction,
    settle: settle,
  );
  return calendar;
}

Future<void> _finish(WidgetTester tester, CalendarHarness calendar) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await calendar.stop(tester);
}

Finder _number(int day) =>
    find.descendant(of: find.byType(MonthGrid), matching: find.text('$day'));

Finder _cell(int day) =>
    find.ancestor(of: _number(day).first, matching: find.byType(InkWell));

Finder _postersIn(Finder cell) =>
    find.descendant(of: cell, matching: find.byType(MonthPoster));

Finder _moreIn(Finder cell) => find.descendant(
  of: cell,
  matching: find.textContaining(RegExp(r'^\+\d+$')),
);

List<String> _titlesIn(WidgetTester tester, Finder cell) => [
  for (final poster in tester.widgetList<MonthPoster>(_postersIn(cell)))
    poster.release.event.title,
];

EpisodeSlot _slot({
  bool hasFile = false,
  bool downloading = false,
  bool monitored = true,
}) => EpisodeSlot(
  hasFile: hasFile,
  downloading: downloading,
  monitored: monitored,
  runtime: const Duration(minutes: 60),
  seriesId: 9,
);

Finder _strip() => find.byType(DayPosterStrip);

Finder _allPosters() => find.byType(MonthPoster);

int _sidewaysScrollers(WidgetTester tester) {
  var found = 0;
  bool visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.hasAction(SemanticsAction.scrollLeft) ||
        data.hasAction(SemanticsAction.scrollRight)) {
      found++;
    }
    node.visitChildren(visit);
    return true;
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

const _busy = 'Thursday, November 26, 2026, Today, ';

void main() {
  group('a day cell of a wide month', () {
    for (final (count, shown, more) in [
      (0, 0, 0),
      (1, 1, 0),
      (2, 2, 0),
      (3, 3, 0),
      (4, 3, 1),
      (5, 3, 2),
      (9, 3, 6),
    ]) {
      testWidgets('with $count releases shows $shown posters and '
          '${more == 0 ? 'no overflow' : '+$more'}', (tester) async {
        final calendar = await _open(
          tester,
          seed: (calendar) => _seed(calendar, 27, count),
        );

        expect(_postersIn(_cell(27)), findsNWidgets(shown));
        if (more == 0) {
          expect(_moreIn(_cell(27)), findsNothing);
        } else {
          expect(
            find.descendant(of: _cell(27), matching: find.text('+$more')),
            findsOneWidget,
          );
        }
        expect(_allPosters(), findsNWidgets(shown));
        final cell = tester.getRect(_cell(27));
        final tops = <double>{};
        for (final poster in _allPosters().evaluate()) {
          final rect = tester.getRect(find.byWidget(poster.widget));
          tops.add(rect.top);
          expect(rect.left, greaterThanOrEqualTo(cell.left));
          expect(rect.right, lessThanOrEqualTo(cell.right));
          expect(rect.width, greaterThanOrEqualTo(16));
        }
        expect(tops.length, lessThanOrEqualTo(1));
        expect(tester.takeException(), isNull);
        await _finish(tester, calendar);
      });
    }

    testWidgets('leads with the releases that air first, whatever the order '
        'they were read in', (tester) async {
      final calendar = await _open(
        tester,
        seed: (calendar) {
          calendar
            ..release('Films', 'Late', _at(27, 22), id: 1)
            ..release('Films', 'Third', _at(27, 12), id: 2)
            ..release('Films', 'First', _at(27, 6), id: 3)
            ..release('Films', 'Fourth', _at(27, 15), id: 4)
            ..release('Films', 'Second', _at(27, 9), id: 5);
        },
      );

      expect(_titlesIn(tester, _cell(27)), ['First', 'Second', 'Third']);
      await _finish(tester, calendar);
    });

    testWidgets('counts releases of both services and keeps the label as it '
        'was', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _open(
        tester,
        seed: (calendar) {
          _seed(calendar, 27, 3);
          calendar
            ..release(
              'Shows',
              'Show - S01E01 - Pilot',
              _at(27, 9),
              kind: CalendarDateKind.airDate,
              group: 'Show',
              mediaKind: MediaKind.episode,
              state: ItemState.downloaded,
            )
            ..release(
              'Shows',
              'Show - S01E02 - Next',
              _at(27, 10),
              id: 2,
              kind: CalendarDateKind.airDate,
              group: 'Show',
              mediaKind: MediaKind.episode,
              state: ItemState.downloaded,
            );
        },
      );

      expect(_postersIn(_cell(27)), findsNWidgets(3));
      expect(
        find.descendant(of: _cell(27), matching: find.text('+2')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Friday, November 27, 2026, 5 releases, 3 missing, 2 downloaded',
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('keeps the posters out of the spoken tree and the day as one '
        'button that reads in order', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _open(
        tester,
        seed: (calendar) {
          _seed(calendar, 26, 2);
          _seed(calendar, 27, 5, firstId: 10);
        },
      );

      expect(find.bySemanticsLabel(RegExp(r'\+2')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Film 27')), findsNothing);
      final today = find.bySemanticsLabel('${_busy}2 releases, 2 missing');
      final tomorrow = find.bySemanticsLabel(
        'Friday, November 27, 2026, 5 releases, 5 missing',
      );
      expect(today, findsOneWidget);
      expect(tomorrow, findsOneWidget);
      expect(
        tester.getSemantics(tomorrow),
        isSemantics(
          label: 'Friday, November 27, 2026, 5 releases, 5 missing',
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getTopLeft(today).dx,
        lessThan(tester.getTopLeft(tomorrow).dx),
      );
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('opens the day when the cell is tapped, on a poster too', (
      tester,
    ) async {
      final calendar = await _open(
        tester,
        seed: (calendar) => _seed(calendar, 27, 4),
      );

      await tester.tap(_postersIn(_cell(27)).first);
      await tester.pumpAndSettle();

      expect(find.text('Friday, November 27, 2026'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.text('Film 27-3'),
        ),
        findsOneWidget,
      );
      await _finish(tester, calendar);
    });

    testWidgets('keeps today outlined and the selected day filled', (
      tester,
    ) async {
      final calendar = await _open(
        tester,
        seed: (calendar) {
          _seed(calendar, 26, 2);
          _seed(calendar, 27, 2, firstId: 10);
        },
      );
      final context = tester.element(find.byType(MonthGrid));
      final colors = Theme.of(context).colorScheme;

      Material material(int day) => tester.widget<Material>(
        find.ancestor(of: _cell(day), matching: find.byType(Material)).first,
      );
      RoundedRectangleBorder shape(int day) =>
          material(day).shape! as RoundedRectangleBorder;

      expect(shape(26).side.color, colors.primary);
      expect(shape(26).side.width, 2);
      expect(material(26).color, colors.surfaceContainerHighest);
      expect(shape(27).side, BorderSide.none);
      expect(material(27).color, isNot(colors.surfaceContainerHighest));
      expect(_postersIn(_cell(26)), findsNWidgets(2));

      await tester.tap(_cell(27));
      await tester.pumpAndSettle();
      expect(material(27).color, colors.surfaceContainerHighest);
      expect(material(26).color, isNot(colors.surfaceContainerHighest));
      expect(shape(26).side.color, colors.primary);
      await _finish(tester, calendar);
    });

    testWidgets('shows posters on the days of the months either side, with '
        'their numbers dimmed', (tester) async {
      final calendar = await _open(
        tester,
        seed: (calendar) {
          _seed(calendar, 3, 4, month: 12);
          _seed(calendar, 1, 1, month: 12, firstId: 20);
        },
      );
      final grid = find.byType(MonthGrid);
      final context = tester.element(grid);
      final colors = Theme.of(context).colorScheme;
      final third = find.ancestor(
        of: _number(3).last,
        matching: find.byType(InkWell),
      );

      expect(_postersIn(third), findsNWidgets(3));
      expect(
        find.descendant(of: third, matching: find.text('+1')),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(_number(3).last).style?.color,
        colors.onSurfaceVariant,
      );
      expect(
        tester.widget<Text>(_number(25).first).style?.color,
        colors.onSurface,
      );
      await _finish(tester, calendar);
    });

    testWidgets('draws each poster in the colour of its state, beside the '
        'icon and the count', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _open(
        tester,
        seed: (calendar) {
          calendar
            ..release('Films', 'Wanted', _at(27, 6), id: 1)
            ..release(
              'Films',
              'Kept',
              _at(27, 7),
              id: 2,
              state: ItemState.downloaded,
            )
            ..release(
              'Films',
              'Coming',
              _at(27, 8),
              id: 3,
              state: ItemState.downloading,
            );
        },
      );
      final context = tester.element(find.byType(MonthGrid));
      final tones = ItemStateColors.ofContext(context);
      Color frame(String title) {
        final poster = find.byWidgetPredicate(
          (widget) =>
              widget is MonthPoster && widget.release.event.title == title,
        );
        final box = tester.widget<DecoratedBox>(
          find
              .descendant(of: poster, matching: find.byType(DecoratedBox))
              .first,
        );
        return ((box.decoration as BoxDecoration).border! as Border).top.color;
      }

      expect(frame('Wanted'), tones.missing.accent);
      expect(frame('Kept'), tones.downloaded.accent);
      expect(frame('Coming'), tones.downloading.accent);
      expect({frame('Wanted'), frame('Kept'), frame('Coming')}, hasLength(3));
      for (final icon in [
        Icons.error_outline,
        Icons.check_circle,
        Icons.downloading,
      ]) {
        expect(
          find.descendant(of: _cell(27), matching: find.byIcon(icon)),
          findsOneWidget,
        );
      }
      expectColourNotAlone(tester);
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('shows the tile of its title where a release has no picture', (
      tester,
    ) async {
      final calendar = await _open(
        tester,
        seed: (calendar) => _seed(calendar, 27, 2, pictures: false),
      );

      expect(_postersIn(_cell(27)), findsNWidgets(2));
      expect(
        find.descendant(
          of: _postersIn(_cell(27)).first,
          matching: find.byType(Image),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: _postersIn(_cell(27)).first,
          matching: find.byType(Icon),
        ),
        findsOneWidget,
      );
      await _finish(tester, calendar);
    });

    testWidgets('puts no poster in an empty day and none in an empty month', (
      tester,
    ) async {
      final calendar = await _open(
        tester,
        seed: (calendar) => _seed(calendar, 27, 2),
      );

      expect(_postersIn(_cell(26)), findsNothing);
      expect(_postersIn(_cell(28)), findsNothing);
      expect(_postersIn(_cell(27)), findsNWidgets(2));
      await _finish(tester, calendar);

      final empty = await _open(tester);
      expect(find.byType(CellPosters), findsNothing);
      expect(_strip(), findsNothing);
      await _finish(tester, empty);
    });

    testWidgets('puts none in a month that failed or is still loading', (
      tester,
    ) async {
      final held = Completer<void>();
      final calendar = await _open(
        tester,
        settle: false,
        seed: (calendar) {
          _seed(calendar, 27, 3);
          calendar.server('Films').held = held;
        },
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CellPosters), findsNothing);
      held.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CellPosters), findsOneWidget);
      await _finish(tester, calendar);

      final failed = await _open(
        tester,
        seed: (calendar) {
          _seed(calendar, 27, 3);
          calendar.server('Films').failure = const Unreachable();
        },
      );
      expect(find.byType(CellPosters), findsNothing);
      expect(tester.takeException(), isNull);
      await _finish(tester, failed);
    });
  });

  group('episodes of one show', () {
    testWidgets('are one poster when the calendar collapses them, and the '
        'count of the cell still counts them all', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(
        tester,
        now: _noon,
        size: const Size(1000, 900),
      );
      await calendar.app.services.preferences.saveCalendarOptions(
        await calendar.app.activeProfile,
        const CalendarOptions(collapse: true),
      );
      for (var i = 0; i < 3; i++) {
        calendar.release(
          'Shows',
          'Show - S01E0$i',
          _at(27, 20 + i),
          kind: CalendarDateKind.airDate,
          id: i + 1,
          group: 'Show',
          mediaKind: MediaKind.episode,
          slot: const EpisodeSlot(
            hasFile: false,
            downloading: false,
            monitored: true,
            runtime: Duration(minutes: 60),
            seriesId: 9,
          ),
        );
      }
      _seed(calendar, 27, 2, firstId: 20);
      await calendar.pump(tester, tab: CalendarTab.month);

      expect(_postersIn(_cell(27)), findsNWidgets(3));
      expect(_moreIn(_cell(27)), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('^Friday, November 27, 2026, 5 releases')),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, calendar);
    });
  });

  group('the width that decides between posters and counts', () {
    testWidgets('puts posters in the cells from 64 dp a cell', (tester) async {
      final calendar = await _open(
        tester,
        size: const Size(912, 900),
        seed: (calendar) => _seed(calendar, 27, 2),
      );

      expect(_postersIn(_cell(27)), findsNWidgets(2));
      expect(_strip(), findsNothing);
      await _finish(tester, calendar);
    });

    testWidgets('leaves the cells to the counts just under it, and leads the '
        'day with a strip', (tester) async {
      final calendar = await _open(
        tester,
        size: const Size(910, 900),
        seed: (calendar) => _seed(calendar, 27, 2),
      );
      await tester.tap(_cell(27));
      await tester.pumpAndSettle();

      expect(find.byType(CellPosters), findsNothing);
      expect(_strip(), findsOneWidget);
      expect(_allPosters(), findsNWidgets(2));
      await _finish(tester, calendar);
    });

    for (final width in [320.0, 360.0, 600.0, 700.0]) {
      testWidgets('keeps the count in the cells at $width dp and leads the '
          'selected day with a poster strip of all its releases', (
        tester,
      ) async {
        final calendar = await _open(
          tester,
          size: Size(width, 900),
          seed: (calendar) => _seed(calendar, 26, 5),
        );

        expect(find.byType(CellPosters), findsNothing);
        expect(_strip(), findsOneWidget);
        expect(
          find.descendant(of: _strip(), matching: find.byType(MonthPoster)),
          findsNWidgets(5),
        );
        expect(
          find.descendant(of: _cell(26), matching: find.byType(DayMarkers)),
          findsOneWidget,
        );
        await _finish(tester, calendar);
      });
    }

    testWidgets('has no strip for a selected day without releases', (
      tester,
    ) async {
      final calendar = await _open(
        tester,
        size: const Size(360, 900),
        seed: (calendar) => _seed(calendar, 27, 3),
      );

      expect(_strip(), findsNothing);
      await tester.tap(_cell(27));
      await tester.pumpAndSettle();
      expect(_strip(), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('puts the strip before the tiles of the day, under its '
        'heading', (tester) async {
      final calendar = await _open(
        tester,
        size: const Size(360, 1400),
        seed: (calendar) => _seed(calendar, 26, 3),
      );

      final heading = tester.getBottomLeft(
        find.text('Thursday, November 26, 2026'),
      );
      final strip = tester.getTopLeft(_strip());
      final tile = tester.getTopLeft(find.byType(ListTile).first);
      expect(strip.dy, greaterThanOrEqualTo(heading.dy));
      expect(tile.dy, greaterThanOrEqualTo(tester.getBottomLeft(_strip()).dy));
      await _finish(tester, calendar);
    });

    testWidgets('does not ask for a request or a picture of its own', (
      tester,
    ) async {
      final calendar = await _open(
        tester,
        seed: (calendar) => _seed(calendar, 27, 4),
      );

      expect(calendar.server('Films').ranges, isNotEmpty);
      final before = calendar.server('Films').ranges.length;
      await tester.tap(_cell(27));
      await tester.pumpAndSettle();
      expect(calendar.server('Films').ranges.length, before);
      await _finish(tester, calendar);
    });
  });

  group('artwork', () {
    testWidgets('on loads the pictures of the cell, resized, from the '
        'releases already read', (tester) async {
      final calendar = await _open(
        tester,
        settle: false,
        seed: (calendar) => _seed(calendar, 27, 2),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      final images = find.descendant(
        of: find.byType(CellPosters),
        matching: find.byType(Image),
      );
      expect(images, findsWidgets);
      for (final element in images.evaluate()) {
        expect((element.widget as Image).image, isA<ResizeImage>());
      }
      await _finish(tester, calendar);
    });

    testWidgets('off makes no request and draws only bundled pictures', (
      tester,
    ) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final calendar = await _open(
        tester,
        artwork: false,
        seed: (calendar) {
          _seed(calendar, 27, 4);
          _seed(calendar, 26, 2, firstId: 20);
        },
      );
      await tester.tap(_cell(27));
      await tester.pumpAndSettle();

      expect(counter.clients, 0);
      expect(find.byType(CellPosters), findsWidgets);
      final pictures = find.descendant(
        of: find.byType(MonthGrid),
        matching: find.byWidgetPredicate((widget) {
          if (widget is Image || widget is FadeInImage) return true;
          if (widget is DecoratedBox) {
            final decoration = widget.decoration;
            return decoration is BoxDecoration && decoration.image != null;
          }
          return false;
        }, skipOffstage: false),
      );
      for (final element in pictures.evaluate()) {
        final widget = element.widget;
        if (widget is Image) {
          var provider = widget.image;
          while (provider is ResizeImage) {
            provider = provider.imageProvider;
          }
          expect(provider, isA<AssetImage>());
        } else {
          fail('a picture other than a bundled asset: $widget');
        }
      }
      await _finish(tester, calendar);
    });

    testWidgets('off also leaves the strip without a network picture', (
      tester,
    ) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final calendar = await _open(
        tester,
        size: const Size(360, 900),
        artwork: false,
        seed: (calendar) => _seed(calendar, 26, 3),
      );

      expect(_strip(), findsOneWidget);
      expect(counter.clients, 0);
      for (final element
          in find
              .descendant(of: _strip(), matching: find.byType(Image))
              .evaluate()) {
        var provider = (element.widget as Image).image;
        while (provider is ResizeImage) {
          provider = provider.imageProvider;
        }
        expect(provider, isA<AssetImage>());
      }
      await _finish(tester, calendar);
    });
  });

  group('the headings of the month and the week', () {
    testWidgets('are shared section headings that a screen reader announces '
        'as headings and live regions', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _open(tester, size: const Size(400, 800));

      expect(
        find.widgetWithText(SectionHeading, 'November 2026'),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.text('November 2026')),
        isSemantics(label: 'November 2026', isHeader: true, isLiveRegion: true),
      );
      await _finish(tester, calendar);

      final week = await _open(
        tester,
        size: const Size(400, 800),
        tab: CalendarTab.week,
      );
      final range = tester.widget<SectionHeading>(find.byType(SectionHeading));
      expect(range.text, contains('Nov 22'));
      expect(
        tester.getSemantics(find.text(range.text)),
        isSemantics(label: range.text, isHeader: true, isLiveRegion: true),
      );
      semantics.dispose();
      await _finish(tester, week);
    });

    testWidgets('sit between the arrows of the month, centred', (tester) async {
      final calendar = await _open(tester, size: const Size(400, 800));

      final heading = tester.getCenter(find.text('November 2026'));
      final previous = tester.getCenter(find.byTooltip('Previous month'));
      final next = tester.getCenter(find.byTooltip('Next month'));
      expect(heading.dx, greaterThan(previous.dx));
      expect(heading.dx, lessThan(next.dx));
      await _finish(tester, calendar);
    });
  });

  group('the heading under large text', () {
    for (final tab in [CalendarTab.month, CalendarTab.week]) {
      testWidgets('goes above the arrows at 200% on ${tab.name}', (
        tester,
      ) async {
        final calendar = await _open(
          tester,
          size: const Size(320, 800),
          textScale: 2,
          tab: tab,
        );

        final heading = tester.getRect(find.byType(SectionHeading));
        for (final tooltip in [
          'Previous month',
          'Previous week',
          'Go to today',
          'Next month',
          'Next week',
        ]) {
          final button = find.byTooltip(tooltip);
          if (button.evaluate().isEmpty) continue;
          final rect = tester.getRect(button);
          expect(
            rect.top,
            greaterThanOrEqualTo(heading.bottom),
            reason: tooltip,
          );
        }
        expect(
          heading.left,
          pageMargin(tester.element(find.byType(SectionHeading))),
        );
        expectTextFits(
          find.descendant(
            of: find.byType(SectionHeading),
            matching: find.byType(Text),
          ),
        );
        await _finish(tester, calendar);
      });
    }
  });

  group('the heading of a wide screen at large text', () {
    for (final direction in TextDirection.values) {
      for (final width in [600.0, 1000.0, 1200.0]) {
        testWidgets('keeps the page margin at $width dp ${direction.name}', (
          tester,
        ) async {
          final calendar = await _open(
            tester,
            size: Size(width, 900),
            textScale: 2,
            direction: direction,
          );

          final element = tester.element(find.byType(SectionHeading));
          final heading = tester.getRect(find.byType(SectionHeading));
          final margin = pageMargin(element);
          if (direction == TextDirection.ltr) {
            expect(heading.left, closeTo(margin, 0.5));
          } else {
            expect(heading.right, closeTo(width - margin, 0.5));
          }
          expect(margin, width > 840 ? (width - 840) / 2 : screenMargin(width));
          await _finish(tester, calendar);
        });
      }
    }
  });

  group('the strip of a day is not read aloud', () {
    testWidgets('leaves the names to the tiles below it', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _open(
        tester,
        size: const Size(360, 1400),
        artwork: false,
        seed: (calendar) => _seed(
          calendar,
          26,
          9,
          pictures: false,
          mediaKind: MediaKind.episode,
        ),
      );

      expect(_strip(), findsOneWidget);
      final strip = tester.getRect(_strip());
      expect(strip.height, greaterThan(0));
      final scroll = find.descendant(
        of: _strip(),
        matching: find.byType(Scrollable),
      );
      expect(scroll, findsOneWidget);
      final state = tester.state<ScrollableState>(scroll);
      expect(state.position.maxScrollExtent, greaterThan(0));
      final withStrip = _sidewaysScrollers(tester);
      await tester.tap(_cell(28));
      await tester.pumpAndSettle();
      expect(_strip(), findsNothing);
      expect(withStrip, _sidewaysScrollers(tester));
      semantics.dispose();
      await _finish(tester, calendar);
    });
  });

  group('a cell is a target of at least 48 dp', () {
    for (final width in [320.0, 360.0, 1000.0]) {
      testWidgets('at $width dp wide, with and without posters', (
        tester,
      ) async {
        final calendar = await _open(
          tester,
          size: Size(width, 900),
          seed: (calendar) {
            _seed(calendar, 27, 5);
            _seed(calendar, 20, 1, firstId: 20);
          },
        );

        for (final day in [20, 21, 27]) {
          final size = tester.getSize(_cell(day));
          expect(size.height, greaterThanOrEqualTo(48), reason: '$day');
          expect(size.width, greaterThanOrEqualTo(48), reason: '$day');
        }
        await _finish(tester, calendar);
      });
    }

    testWidgets('and a tap in its corner opens the day', (tester) async {
      final calendar = await _open(
        tester,
        size: const Size(320, 900),
        seed: (calendar) => _seed(calendar, 27, 2),
      );

      final rect = tester.getRect(_cell(27));
      await tester.tapAt(rect.bottomRight - const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byType(DayHeading), findsOneWidget);
      expect(
        tester.widget<DayHeading>(find.byType(DayHeading)).text,
        contains('27'),
      );
      await _finish(tester, calendar);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('the arrows of the heading are 48 dp at $scale', (
        tester,
      ) async {
        final calendar = await _open(
          tester,
          size: const Size(320, 900),
          textScale: scale,
        );

        for (final icon in [
          Icons.chevron_left,
          Icons.today_outlined,
          Icons.chevron_right,
        ]) {
          final button = find.widgetWithIcon(IconButton, icon);
          expect(button, findsOneWidget);
          final size = tester.getSize(button);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
        await _finish(tester, calendar);
      });
    }

    testWidgets('and a poster of the strip is 48 dp wide, framed', (
      tester,
    ) async {
      final calendar = await _open(
        tester,
        size: const Size(360, 900),
        seed: (calendar) => _seed(calendar, 26, 2),
      );

      for (final element
          in find
              .descendant(of: _strip(), matching: find.byType(MonthPoster))
              .evaluate()) {
        final size = tester.getSize(find.byWidget(element.widget));
        expect(size.width, 48);
        expect(size.height, closeTo(72, 0.5));
      }
      await _finish(tester, calendar);
    });
  });

  group('large text and themes', () {
    for (final (name, dark, black) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      for (final width in [320.0, 1000.0]) {
        testWidgets('hold from 100% to 300% at $width dp in $name', (
          tester,
        ) async {
          tester.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final semantics = tester.ensureSemantics();
          final calendar = await _open(
            tester,
            size: Size(width, 3000),
            trueBlack: black,
            seed: (calendar) {
              _seed(calendar, 26, 5);
              _seed(calendar, 27, 7, firstId: 20);
              calendar.release(
                'Films',
                'A Very Long Title That Must Wrap Over All Of Its Lines',
                _at(26, 23),
                id: 99,
              );
            },
          );

          for (var scale = 1.0; scale <= 3.0; scale += 0.5) {
            await calendar.pump(
              tester,
              tab: CalendarTab.month,
              textScale: scale,
              trueBlack: black,
            );
            await tester.pumpAndSettle();

            final scaler = MediaQuery.textScalerOf(
              tester.element(find.byType(MonthGrid)),
            );
            expect(scaler.scale(10), closeTo(10 * scale, 0.001));
            expect(tester.takeException(), isNull, reason: '$scale');
            final heading = find.text('November 2026');
            final paragraph =
                heading.evaluate().single.renderObject! as RenderParagraph;
            expect(paragraph.didExceedMaxLines, isFalse, reason: '$scale');
            expectTextFits(heading);
            for (final element
                in find
                    .descendant(
                      of: find.byType(MonthGrid),
                      matching: find.byType(Text),
                    )
                    .evaluate()) {
              final text = element.renderObject;
              if (text is RenderParagraph) {
                expect(
                  text.didExceedMaxLines,
                  isFalse,
                  reason: '${text.text.toPlainText()} at $scale',
                );
              }
            }
            if (width >= 1000) {
              expect(_postersIn(_cell(27)), findsNWidgets(3));
              expect(
                find.descendant(of: _cell(27), matching: find.text('+4')),
                findsOneWidget,
              );
            } else {
              expect(_strip(), findsOneWidget);
            }
          }
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await _finish(tester, calendar);
        });
      }
    }
  });

  group('the strip of a collapsed series', () {
    for (final collapse in [true, false]) {
      testWidgets(
        'has ${collapse ? 'one poster for the series' : 'a poster '
                  'for each episode'} at 360 dp',
        (tester) async {
          final calendar = await CalendarHarness.start(
            tester,
            now: _noon,
            size: const Size(360, 1400),
          );
          await calendar.app.services.preferences.saveCalendarOptions(
            await calendar.app.activeProfile,
            CalendarOptions(collapse: collapse),
          );
          for (var i = 0; i < 3; i++) {
            calendar.release(
              'Shows',
              'Show - S01E0$i',
              _at(26, 20 + i),
              kind: CalendarDateKind.airDate,
              id: i + 1,
              group: 'Show',
              mediaKind: MediaKind.episode,
              slot: _slot(),
            );
          }
          _seed(calendar, 26, 2, firstId: 20);
          await calendar.pump(tester, tab: CalendarTab.month);

          final posters = find.descendant(
            of: _strip(),
            matching: find.byType(MonthPoster),
          );
          expect(posters, findsNWidgets(collapse ? 3 : 5));
          expect(find.byType(CellPosters), findsNothing);
          await _finish(tester, calendar);
        },
      );
    }
  });

  group('the heading switches at 130% text', () {
    for (final (name, now) in [
      ('September 2026', DateTime(2026, 9, 15, 12)),
      ('November 2026', DateTime(2026, 11, 26, 12)),
    ]) {
      testWidgets('keeps $name beside the arrows at 129% on 320 dp, whole', (
        tester,
      ) async {
        final calendar = await _open(
          tester,
          size: const Size(320, 900),
          textScale: 1.29,
          now: now,
        );

        final heading = find.text(name);
        final rect = tester.getRect(heading);
        final previous = tester.getRect(find.byTooltip('Previous month'));
        expect(rect.top, lessThan(previous.bottom));
        expect(rect.left, greaterThan(previous.right - 1));
        final paragraph =
            heading.evaluate().single.renderObject! as RenderParagraph;
        expect(paragraph.didExceedMaxLines, isFalse);
        expectTextFits(heading);
        expect(tester.takeException(), isNull);
        await _finish(tester, calendar);
      });
    }

    testWidgets('stacks above the arrows at 131%', (tester) async {
      final calendar = await _open(
        tester,
        size: const Size(320, 900),
        textScale: 1.31,
      );

      final heading = tester.getRect(find.byType(SectionHeading));
      for (final tooltip in ['Previous month', 'Go to today', 'Next month']) {
        expect(
          tester.getRect(find.byTooltip(tooltip)).top,
          greaterThanOrEqualTo(heading.bottom - 0.5),
          reason: tooltip,
        );
      }
      await _finish(tester, calendar);
    });

    for (final direction in TextDirection.values) {
      testWidgets('keeps the arrows at the two edges when stacked, '
          '${direction.name}', (tester) async {
        final calendar = await _open(
          tester,
          size: const Size(400, 900),
          textScale: 2,
          direction: direction,
        );

        final previous = tester.getRect(find.byTooltip('Previous month'));
        final next = tester.getRect(find.byTooltip('Next month'));
        final today = tester.getRect(find.byTooltip('Go to today'));
        if (direction == TextDirection.ltr) {
          expect(previous.left, lessThanOrEqualTo(8));
          expect(next.right, greaterThanOrEqualTo(392));
          expect(today.right, lessThanOrEqualTo(next.left + 0.5));
        } else {
          expect(previous.right, greaterThanOrEqualTo(392));
          expect(next.left, lessThanOrEqualTo(8));
          expect(today.left, greaterThanOrEqualTo(next.right - 0.5));
        }
        await _finish(tester, calendar);
      });
    }
  });

  group('a window narrower than a tablet', () {
    for (final (width, posters) in [
      (455.0, false),
      (456.0, true),
      (520.0, true),
      (599.0, true),
    ]) {
      testWidgets(
        'of $width dp ${posters ? 'puts the posters in the cells' : 'leads the day with the strip'}',
        (tester) async {
          final calendar = await _open(
            tester,
            size: Size(width, 900),
            seed: (calendar) => _seed(calendar, 27, 5),
          );

          if (posters) {
            expect(_postersIn(_cell(27)), findsNWidgets(3));
            expect(_strip(), findsNothing);
          } else {
            expect(find.byType(CellPosters), findsNothing);
            await tester.tap(_cell(27));
            await tester.pumpAndSettle();
            expect(_strip(), findsOneWidget);
          }
          await _finish(tester, calendar);
        },
      );
    }
  });

  group('the strip and the cell posters at every width', () {
    final widths = <double>{
      for (var w = 320.0; w <= 1300; w += 40) w,
      455,
      456,
      599,
      600,
      910,
      911,
      912,
      913,
    }.toList()..sort();
    for (final width in widths) {
      testWidgets('show one of the two at $width dp', (tester) async {
        final calendar = await _open(
          tester,
          size: Size(width, 900),
          artwork: false,
          seed: (calendar) {
            _seed(calendar, 26, 3);
            _seed(calendar, 27, 3, firstId: 20);
          },
        );

        final grid = width < 600 ? width : width / 2;
        final inCells = grid >= 456;
        expect(find.byType(CellPosters).evaluate().isNotEmpty, inCells);
        expect(_strip().evaluate().isNotEmpty, !inCells);
        expect(
          find.byType(CellPosters).evaluate().isNotEmpty !=
              _strip().evaluate().isNotEmpty,
          isTrue,
        );
        if (inCells) {
          expect(_postersIn(_cell(26)), findsNWidgets(3));
          expect(_postersIn(_cell(27)), findsNWidgets(3));
        } else {
          expect(
            find.descendant(of: _strip(), matching: find.byType(MonthPoster)),
            findsNWidgets(3),
          );
        }
        await _finish(tester, calendar);
      });
    }
  });

  group('the frame of a poster', () {
    Color frame(WidgetTester tester, String title) {
      final poster = find.byWidgetPredicate(
        (widget) =>
            widget is MonthPoster && widget.release.event.title == title,
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: poster, matching: find.byType(DecoratedBox)).first,
      );
      return ((box.decoration as BoxDecoration).border! as Border).top.color;
    }

    testWidgets('has the colour of each state of an item', (tester) async {
      final calendar = await _open(
        tester,
        artwork: false,
        seed: (calendar) {
          for (final (i, state) in ItemState.values.indexed) {
            calendar.release(
              'Films',
              'State ${state.name}',
              _at(3 + i, 20),
              id: i + 1,
              state: state,
              images: _poster('s$i'),
            );
          }
        },
      );
      final tones = ItemStateColors.ofContext(
        tester.element(find.byType(MonthGrid)),
      );

      for (final state in ItemState.values) {
        expect(
          frame(tester, 'State ${state.name}'),
          tones.of(state).accent,
          reason: state.name,
        );
      }
      await _finish(tester, calendar);
    });

    testWidgets('has the colour of each status of an episode', (tester) async {
      final calendar = await _open(
        tester,
        artwork: false,
        seed: (calendar) {
          for (final (i, (name, slot, at)) in [
            ('downloaded', _slot(hasFile: true), _at(3, 20)),
            ('downloading', _slot(downloading: true), _at(4, 20)),
            ('unmonitored', _slot(monitored: false), _at(5, 20)),
            ('onAir', _slot(), DateTime(2026, 11, 26, 11, 30).toUtc()),
            ('missing', _slot(), _at(7, 20)),
            ('unaired', _slot(), _at(28, 20)),
          ].indexed) {
            calendar.release(
              'Shows',
              'Status $name',
              at,
              kind: CalendarDateKind.airDate,
              id: i + 1,
              group: 'Status $name',
              mediaKind: MediaKind.episode,
              slot: slot,
            );
          }
        },
      );
      final context = tester.element(find.byType(MonthGrid));
      final tones = ItemStateColors.ofContext(context);

      expect(frame(tester, 'Status downloaded'), tones.downloaded.accent);
      expect(frame(tester, 'Status downloading'), tones.downloading.accent);
      expect(frame(tester, 'Status unmonitored'), tones.unmonitored.accent);
      expect(frame(tester, 'Status onAir'), tones.onAir.accent);
      expect(frame(tester, 'Status missing'), tones.missing.accent);
      expect(frame(tester, 'Status unaired'), tones.unreleased.accent);
      await _finish(tester, calendar);
    });

    testWidgets('of a collapsed series takes the most urgent of its '
        'episodes', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: _noon,
        size: const Size(1000, 900),
      );
      await calendar.app.services.preferences.saveCalendarOptions(
        await calendar.app.activeProfile,
        const CalendarOptions(collapse: true),
      );
      for (final (i, slot) in [
        _slot(hasFile: true),
        _slot(),
        _slot(hasFile: true),
      ].indexed) {
        calendar.release(
          'Shows',
          'Group - E$i',
          _at(10, 8 + i),
          kind: CalendarDateKind.airDate,
          id: i + 1,
          group: 'Group',
          mediaKind: MediaKind.episode,
          slot: slot,
        );
      }
      await calendar.pump(tester, tab: CalendarTab.month);

      expect(_postersIn(_cell(10)), findsNWidgets(1));
      final tones = ItemStateColors.ofContext(
        tester.element(find.byType(MonthGrid)),
      );
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: _postersIn(_cell(10)),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        ((box.decoration as BoxDecoration).border! as Border).top.color,
        tones.missing.accent,
      );
      await _finish(tester, calendar);
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      test('is at least 3:1 against the page and a selected cell in $name', () {
        double ratio(Color a, Color b) {
          final x = a.computeLuminance();
          final y = b.computeLuminance();
          final hi = x > y ? x : y;
          final lo = x > y ? y : x;
          return (hi + 0.05) / (lo + 0.05);
        }

        final tones = theme.extension<ItemStateColors>()!;
        for (final tone in [
          tones.missing,
          tones.downloading,
          tones.downloaded,
          tones.partial,
          tones.needsAttention,
          tones.unreleased,
          tones.unmonitored,
          tones.onAir,
        ]) {
          expect(
            ratio(tone.accent, theme.scaffoldBackgroundColor),
            greaterThanOrEqualTo(3),
            reason: 'page ${tone.accent}',
          );
          expect(
            ratio(tone.accent, theme.colorScheme.surfaceContainerHighest),
            greaterThanOrEqualTo(3),
            reason: 'selected ${tone.accent}',
          );
        }
      });
    }
  });

  group('saved data after a failed refresh', () {
    testWidgets('keeps the posters of the cells and says so', (tester) async {
      final calendar = await _open(
        tester,
        seed: (calendar) => _seed(calendar, 27, 4),
      );
      expect(_postersIn(_cell(27)), findsNWidgets(3));

      calendar.server('Films').failure = const Unreachable();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(_postersIn(_cell(27)), findsNWidgets(3));
      expect(
        find.descendant(of: _cell(27), matching: find.text('+1')),
        findsOneWidget,
      );
      await _finish(tester, calendar);
    });

    testWidgets('keeps the strip of the day and says so', (tester) async {
      final calendar = await _open(
        tester,
        size: const Size(360, 900),
        seed: (calendar) => _seed(calendar, 26, 4),
      );
      expect(_strip(), findsOneWidget);

      calendar.server('Films').failure = const Unreachable();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(
        find.descendant(of: _strip(), matching: find.byType(MonthPoster)),
        findsNWidgets(4),
      );
      await _finish(tester, calendar);
    });
  });

  group('right to left', () {
    testWidgets('mirrors the grid and keeps the posters inside their cell', (
      tester,
    ) async {
      final calendar = await _open(
        tester,
        direction: TextDirection.rtl,
        seed: (calendar) => _seed(calendar, 27, 5),
      );

      expect(
        tester.getTopLeft(_number(1).first).dx,
        greaterThan(tester.getTopLeft(_number(7).first).dx),
      );
      final cell = tester.getRect(_cell(27));
      for (final poster in _postersIn(_cell(27)).evaluate()) {
        final rect = tester.getRect(find.byWidget(poster.widget));
        expect(rect.left, greaterThanOrEqualTo(cell.left));
        expect(rect.right, lessThanOrEqualTo(cell.right));
      }
      expect(_postersIn(_cell(27)), findsNWidgets(3));
      await _finish(tester, calendar);
    });

    for (final direction in TextDirection.values) {
      for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
        testWidgets('keeps the strip and the posters inside the page at '
            '$width dp ${direction.name}', (tester) async {
          final calendar = await _open(
            tester,
            size: Size(width, 1200),
            artwork: false,
            direction: direction,
            seed: (calendar) {
              _seed(calendar, 26, 5);
              _seed(calendar, 27, 5, firstId: 40);
            },
          );
          final window = Rect.fromLTWH(0, 0, width, 1200);
          final cells = find.byType(CellPosters);
          final strip = _strip();
          expect(cells.evaluate().length + strip.evaluate().length, isNonZero);
          for (final poster in _allPosters().evaluate()) {
            final rect = tester.getRect(find.byWidget(poster.widget));
            expect(window.contains(rect.topLeft), isTrue, reason: '$rect');
          }
          if (strip.evaluate().isNotEmpty) {
            final first = tester.getRect(_allPosters().first);
            final column = width < 600 ? width : width / 2;
            final margin = width < 600 ? pageMargin(tester.element(strip)) : 16;
            final stripLeft = direction == TextDirection.ltr
                ? (width < 600 ? 0 : column) + margin
                : (width < 600 ? width : column) - margin;
            expect(
              direction == TextDirection.ltr ? first.left : first.right,
              closeTo(stripLeft, 0.5),
            );
          }
          await _finish(tester, calendar);
        });
      }
    }
  });
}
