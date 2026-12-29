library;

import 'package:arr_client/features/calendar/calendar_tiles.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry;
import 'services_strip_test.dart' show location, noon, tapTile, tile;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
};

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  List<String> names = const ['Shows'],
  String open = 'Shows',
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: names,
    size: size,
    category: ModuleCategory.series,
    offers: _offers,
  );
  seed?.call(home);
  await home.pump(tester, textScale: textScale);
  await tapTile(tester, open);
  await tester.pumpAndSettle();
  await openServiceDetails(tester);
  return home;
}

void main() {
  testWidgets('shows what is on air now and what airs next', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..airing(
          'Shows',
          'Slow Horses - S06E02',
          DateTime(2026, 11, 26, 11, 45),
        )
        ..airing(
          'Shows',
          'Andor - S02E03',
          DateTime(2026, 11, 26, 21),
          id: 2,
          state: ItemState.unreleased,
        )
        ..airing(
          'Shows',
          'Severance - S03E01',
          DateTime(2026, 11, 27, 20),
          id: 3,
          state: ItemState.unreleased,
        )
        ..airing(
          'Shows',
          'Already Over - S01E01',
          DateTime(2026, 11, 26, 9),
          id: 4,
        ),
    );

    expect(location(tester), '/service/${home.ids['Shows']}');
    expect(find.text('Now and next'), findsOneWidget);
    expect(find.text('On air now'), findsOneWidget);
    expect(find.textContaining('Since 11:45'), findsOneWidget);
    expect(inBlocks(find.text('Slow Horses - S06E02')), findsOneWidget);
    expect(inBlocks(find.text('Today 9:00 PM')), findsOneWidget);
    expect(inBlocks(find.text('Tomorrow 8:00 PM')), findsOneWidget);
    expect(inBlocks(find.text('Andor - S02E03')), findsOneWidget);
    expect(inBlocks(find.text('Severance - S03E01')), findsOneWidget);
    expect(inBlocks(find.text('Already Over - S01E01')), findsNothing);
    await home.stop(tester);
  });

  testWidgets('ends the on air state at the end of the runtime', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home.airing(
        'Shows',
        'Slow Horses - S06E02',
        DateTime(2026, 11, 26, 11, 30),
      ),
    );

    expect(find.text('On air now'), findsNothing);
    expect(inBlocks(find.text('Slow Horses - S06E02')), findsNothing);
    await home.stop(tester);
  });

  testWidgets('reads each cell as one sentence with its state word', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(
      tester,
      seed: (home) => home.airing(
        'Shows',
        'Slow Horses - S06E02',
        DateTime(2026, 11, 26, 11, 45),
      ),
    );

    expect(
      find.bySemanticsLabel(
        RegExp(r'^Slow Horses - S06E02, Since 11:45.*, On air now$'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('shows what downloads now, with its progress', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home.server('Shows').queue.items = [
        entry(1, 'Slow.Horses.S06E02.1080p'),
      ],
    );

    expect(find.text('Downloading now'), findsOneWidget);
    expect(find.text('Slow.Horses.S06E02.1080p'), findsOneWidget);
    expect(find.textContaining('50%'), findsWidgets);
    expect([
      for (final bar in tester.widgetList<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      ))
        bar.value,
    ], contains(0.5));
    await home.stop(tester);
  });

  testWidgets('shows the episodes that arrived in the last days', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..imported('Shows', 'Andor - S02E03', DateTime(2026, 11, 26, 8))
        ..imported(
          'Shows',
          'Long Ago - S01E01',
          DateTime(2026, 11, 10, 8),
          id: 2,
        ),
    );

    expect(find.text('Recently added'), findsOneWidget);
    expect(railCard('Recently added', 'Andor - S02E03'), findsOneWidget);
    expect(find.text('Long Ago - S01E01'), findsNothing);
    expect(
      find.descendant(
        of: railCard('Recently added', 'Andor - S02E03'),
        matching: find.text('Today'),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a downloaded card says it by colour and icon, not by a footer', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(
      tester,
      seed: (home) =>
          home.imported('Shows', 'Andor - S02E03', DateTime(2026, 11, 26, 8)),
    );

    final card = inRail(
      'Recently added',
      find.ancestor(
        of: find.text('Andor - S02E03'),
        matching: find.byType(PosterCard),
      ),
    );
    expect(card, findsOneWidget);
    expect(tester.widget<PosterCard>(card).chip?.label, 'Downloaded');
    expect(find.byIcon(Icons.check_circle), findsWidgets);
    expect(
      find.bySemanticsLabel(RegExp(r'^Andor - S02E03, Downloaded, Today')),
      findsOneWidget,
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('a card of an ambiguous state keeps the word', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home.airing(
        'Shows',
        'Andor - S02E03',
        DateTime(2026, 11, 26, 21),
        state: ItemState.unreleased,
      ),
    );

    expect(inBlocks(find.text('Not yet aired')), findsOneWidget);
    expect(inBlocks(find.text('Today 9:00 PM')), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the next air date reads short and speaks in full', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(
      tester,
      seed: (home) => home.airing(
        'Shows',
        'Severance - S03E01',
        DateTime(2026, 12, 8, 12),
        state: ItemState.unreleased,
      ),
    );

    expect(inBlocks(find.text('Tue 8 Dec')), findsOneWidget);
    expect(inBlocks(find.textContaining('Next')), findsNothing);
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Severance - S03E01, Tuesday, December 8, 2026, 12:00 PM, '),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('says that nothing is new, and nothing airs', (tester) async {
    final home = await _open(tester);

    expect(find.text('Recently added'), findsNothing);
    expect(find.text('Nothing coming up in the next 30 days.'), findsOneWidget);
    expect(find.text('Nothing is in the queue.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('counts the week with a word beside each number', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..airing(
          'Shows',
          'A',
          DateTime(2026, 11, 23, 20),
          state: ItemState.downloaded,
        )
        ..airing(
          'Shows',
          'B',
          DateTime(2026, 11, 24, 20),
          id: 2,
          state: ItemState.downloaded,
        )
        ..airing('Shows', 'C', DateTime(2026, 11, 25, 20), id: 3)
        ..airing(
          'Shows',
          'D',
          DateTime(2026, 11, 26, 21),
          id: 4,
          state: ItemState.unreleased,
        ),
    );

    expect(find.text('This week'), findsOneWidget);
    expect(
      find.text('Downloaded 2 of 3 aired this week, 66%.'),
      findsOneWidget,
    );
    for (final (word, count) in [
      ('Aired', '3'),
      ('Downloaded', '2'),
      ('Missing', '1'),
    ]) {
      final stat = find.ancestor(
        of: find.text(word),
        matching: find.byType(MergeSemantics),
      );
      expect(
        find.descendant(of: stat.first, matching: find.text(count)),
        findsOneWidget,
        reason: word,
      );
    }
    await home.stop(tester);
  });

  testWidgets('counts every episode that aired, monitored or not', (
    tester,
  ) async {
    final home = await _open(
      tester,
      names: const ['Shows', 'Anime'],
      seed: (home) {
        var id = 0;
        void add(
          String name,
          DateTime at,
          ItemState state, {
          bool monitored = true,
        }) {
          id++;
          home.airing(
            name,
            'Episode $id',
            at,
            id: id,
            state: state,
            monitored: monitored,
          );
        }

        add('Shows', DateTime(2026, 11, 22, 20), ItemState.downloaded);
        add('Shows', DateTime(2026, 11, 23, 20), ItemState.downloaded);
        add('Shows', DateTime(2026, 11, 24, 23, 30), ItemState.downloaded);
        add('Shows', DateTime(2026, 11, 25, 0, 30), ItemState.downloaded);
        add('Shows', DateTime(2026, 11, 25, 20), ItemState.downloaded);
        add('Shows', DateTime(2026, 11, 26, 8), ItemState.downloaded);
        for (final day in [22, 23, 25]) {
          add(
            'Shows',
            DateTime(2026, 11, day, 21),
            ItemState.downloaded,
            monitored: false,
          );
        }
        add('Shows', DateTime(2026, 11, 24, 21), ItemState.missing);
        add('Shows', DateTime(2026, 11, 26, 9), ItemState.missing);
        add(
          'Shows',
          DateTime(2026, 11, 25, 22),
          ItemState.unmonitored,
          monitored: false,
        );
        add('Shows', DateTime(2026, 11, 26, 21), ItemState.unreleased);
        add('Anime', DateTime(2026, 11, 24, 20), ItemState.downloaded);
        add('Anime', DateTime(2026, 11, 24, 21), ItemState.missing);
      },
    );

    expect(
      find.text('Downloaded 9 of 12 aired this week, 75%.'),
      findsOneWidget,
    );
    for (final (word, count) in [
      ('Aired', '12'),
      ('Downloaded', '9'),
      ('Missing', '2'),
    ]) {
      final stat = find.ancestor(
        of: find.text(word),
        matching: find.byType(MergeSemantics),
      );
      expect(
        find.descendant(of: stat.first, matching: find.text(count)),
        findsOneWidget,
        reason: word,
      );
    }
    await home.stop(tester);
  });

  testWidgets('says when nothing has aired this week', (tester) async {
    final home = await _open(tester);

    expect(find.text('Nothing has aired this week yet.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('says a calm sentence for a download that waits with trouble', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(
      tester,
      seed: (home) => home.server('Shows').queue.items = [
        entry(
          1,
          'Waiting.Show',
          status: QueueStatus.delayed,
          severity: QueueSeverity.warning,
          eta: null,
          messages: ['No files found are eligible for import'],
        ),
        entry(
          2,
          'Plain.Show',
          status: QueueStatus.delayed,
          eta: null,
          trackedState: TrackedState.unknown,
        ),
      ],
    );

    expect(
      find.bySemanticsLabel(
        RegExp(r'^Waiting.Show, Taking longer than usual,'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('eligible'), findsNothing);
    expect(find.textContaining('Download client warning'), findsNothing);
    semantics.dispose();
    await home.stop(tester);
  });

  for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
    testWidgets('keeps the calm sentence of a download card whole at 320 dp '
        'and $scale x text', (tester) async {
      final home = await _open(
        tester,
        size: const Size(320, 4000),
        textScale: scale,
        seed: (home) => home.server('Shows').queue.items = [
          entry(
            1,
            'Waiting.Show',
            status: QueueStatus.delayed,
            severity: QueueSeverity.warning,
            eta: null,
            messages: ['No files found are eligible for import'],
          ),
        ],
      );

      final line = find.text('Taking longer than usual');
      expect(line, findsOneWidget);
      final text = tester.widget<Text>(line);
      expect(text.maxLines, isNull);
      expect(text.overflow, isNot(TextOverflow.ellipsis));
      expect(
        tester.renderObject<RenderParagraph>(line).didExceedMaxLines,
        isFalse,
      );
      expectTextFits(line);
      await home.stop(tester);
    });
  }

  testWidgets('leads to the missing episodes and the queue', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home.server('Shows').queue.items = [entry(1, 'One')],
    );

    expect(find.text('Downloading (1)'), findsOneWidget);
    await tester.tap(find.text('Missing episodes'));
    await tester.pumpAndSettle();

    expect(location(tester), '/more/wanted');
    await home.stop(tester);
  });

  testWidgets('opens the statistics of the service', (tester) async {
    final home = await _open(tester);

    await tester.tap(find.text('Statistics'));
    await tester.pumpAndSettle();

    expect(location(tester), '/services/${home.ids['Shows']}/statistics');
    expect(find.text('Statistics'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('opens the status of the service', (tester) async {
    final home = await _open(tester);

    final button = find.widgetWithText(FilledButton, 'Status');
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(location(tester), '/services/${home.ids['Shows']}/status');
    expect(find.text('Status'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('keeps the other shortcuts, and not the ones it replaces', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(find.widgetWithText(ListTile, 'Wanted'), findsNothing);
    expect(find.text('Queue'), findsNothing);
    expect(find.text('Coming up'), findsNothing);
    expect(find.text('Active downloads'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Status'), findsNothing);
    expect(find.text('Open'), findsNothing);
    await openServiceMore(tester);
    expect(find.text('Open'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Wanted'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Queue'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Status'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a block that fails does not stop the others', (tester) async {
    final home = await _open(
      tester,
      seed: (home) {
        home.server('Shows').queue.items = [entry(1, 'Still Downloading')];
        home.server('Shows').failure = const ServerError(statusCode: 500);
      },
    );

    expect(find.text('Retry'), findsNWidgets(4));
    expect(find.text('Still Downloading'), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('retries a block alone', (tester) async {
    final home = await _open(
      tester,
      seed: (home) =>
          home.server('Shows').failure = const ServerError(statusCode: 500),
    );
    final reads = home.server('Shows').eventReads;
    home.server('Shows').failure = null;
    home.airing('Shows', 'Slow Horses - S06E02', DateTime(2026, 11, 26, 21));

    await tester.tap(
      find
          .descendant(
            of: find.byType(ServiceNotice<CalendarEvent>),
            matching: find.text('Retry'),
          )
          .first,
    );
    await tester.pumpAndSettle();

    expect(home.server('Shows').eventReads, reads + 1);
    expect(inBlocks(find.text('Slow Horses - S06E02')), findsOneWidget);
    expect(find.text('Retry'), findsNWidgets(3));
    expect(
      find.ancestor(
        of: find.text('Retry'),
        matching: find.byType(ServiceNotice<ImportedItem>),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('reads each of the calendar ranges once on opening', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(home.server('Shows').eventReads, 2);
    await home.stop(tester);
  });

  testWidgets('two instances each show only their own data', (tester) async {
    final home = await _open(
      tester,
      names: const ['Shows', 'Anime'],
      seed: (home) {
        home
          ..airing('Shows', 'Show Episode', DateTime(2026, 11, 26, 11, 45))
          ..airing(
            'Anime',
            'Anime Episode',
            DateTime(2026, 11, 26, 11, 50),
            id: 2,
          )
          ..imported('Shows', 'Show Import', DateTime(2026, 11, 26, 8))
          ..imported('Anime', 'Anime Import', DateTime(2026, 11, 26, 9), id: 2);
        home.server('Shows').queue.items = [entry(1, 'Show.Download')];
        home.server('Anime').queue.items = [entry(2, 'Anime.Download')];
      },
    );

    expect(location(tester), '/service/${home.ids['Shows']}');
    expect(inBlocks(find.text('Show Episode')), findsOneWidget);
    expect(railCard('Recently added', 'Show Import'), findsOneWidget);
    expect(find.text('Show.Download'), findsOneWidget);
    expect(find.text('Anime Episode'), findsNothing);
    expect(find.text('Anime Import'), findsNothing);
    expect(find.text('Anime.Download'), findsNothing);
    expect(find.text('Downloaded 0 of 1 aired this week, 0%.'), findsOneWidget);
    expect(home.server('Shows').eventReads, 2);
    expect(home.server('Anime').eventReads, 1);

    final back = find.byType(BackButton);
    await tester.tap(back);
    await tester.pumpAndSettle();
    await tester.tap(tile('Anime').first);
    await tester.pumpAndSettle();

    expect(location(tester), '/service/${home.ids['Anime']}');
    await openServiceDetails(tester);
    expect(inBlocks(find.text('Anime Episode')), findsOneWidget);
    expect(railCard('Recently added', 'Anime Import'), findsOneWidget);
    expect(find.text('Anime.Download'), findsOneWidget);
    expect(find.text('Show Episode'), findsNothing);
    expect(find.text('Show Import'), findsNothing);
    expect(find.text('Show.Download'), findsNothing);
    expect(find.text('Downloaded 0 of 1 aired this week, 0%.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('colours each part of the week bar for what it is', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        var id = 0;
        void add(int count, DateTime at, ItemState state, {bool on = true}) {
          for (var i = 0; i < count; i++) {
            home.airing(
              'Shows',
              'Episode ${++id}',
              at,
              id: id,
              state: state,
              monitored: on,
            );
          }
        }

        add(1, DateTime(2026, 11, 24, 20), ItemState.downloaded);
        add(2, DateTime(2026, 11, 24, 21), ItemState.downloading);
        add(3, DateTime(2026, 11, 26, 11, 45), ItemState.missing);
        add(4, DateTime(2026, 11, 25, 20), ItemState.missing, on: false);
        add(5, DateTime(2026, 11, 25, 21), ItemState.missing);
      },
    );

    const colors = ItemStateColors.light;
    final segments = find.descendant(
      of: find.byKey(const ValueKey('week-split-bar')),
      matching: find.byType(ColoredBox),
    );
    expect(
      [
        for (final box in tester.widgetList<ColoredBox>(segments))
          (
            tester
                .widget<Expanded>(
                  find
                      .ancestor(
                        of: find.byWidget(box),
                        matching: find.byType(Expanded),
                      )
                      .first,
                )
                .flex,
            box.color,
          ),
      ],
      [
        (1, colors.downloaded.accent),
        (2, colors.downloading.accent),
        (3, colors.onAir.accent),
        (4, colors.unmonitored.accent),
        (5, colors.missing.accent),
      ],
    );
    await home.stop(tester);
  });

  for (final (name, dark) in [('light', false), ('dark', true)]) {
    testWidgets('is accessible at 320dp and 200% text, $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 568),
        textScale: 2,
        seed: (home) {
          home
            ..airing(
              'Shows',
              'A very long title of a show - S06E02 - A long episode name',
              DateTime(2026, 11, 26, 11, 45),
            )
            ..airing(
              'Shows',
              'Andor - S02E03',
              DateTime(2026, 11, 26, 21),
              id: 2,
              state: ItemState.unreleased,
            )
            ..airing('Shows', 'Missing One', DateTime(2026, 11, 25, 20), id: 3)
            ..imported('Shows', 'Arrived - S01E01', DateTime(2026, 11, 26, 8));
          home.server('Shows').queue.items = [
            entry(1, 'Slow.Horses.S06E02.1080p.WEB-DL'),
          ];
        },
      );

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(
        tester,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      semantics.dispose();
      await home.stop(tester);
    });
  }
}
