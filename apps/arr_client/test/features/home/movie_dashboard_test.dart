library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry, step;
import 'services_strip_test.dart' show location, noon, tapTile;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  double textScale = 1,
  List<String> names = const ['Films'],
  String open = 'Films',
  DisplayPreferences display = const DisplayPreferences(),
  DateTime? now,
  bool trueBlack = false,
  bool settled = true,
  Completer<void>? hold,
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: now ?? noon,
    names: names,
    size: size,
    category: ModuleCategory.movies,
    offers: _offers,
  );
  seed?.call(home);
  await home.pump(
    tester,
    textScale: textScale,
    display: display,
    trueBlack: trueBlack,
  );
  home.server(open).held = hold;
  await tapTile(tester, open);
  if (settled) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
  await openServiceDetails(tester);
  return home;
}

Finder _section(String heading) =>
    find.ancestor(of: find.text(heading), matching: find.byType(Column)).first;

void _expectCount(String heading, String word, String count) => expect(
  find.descendant(
    of: find.descendant(
      of: _section(heading),
      matching: find.widgetWithText(MergeSemantics, word),
    ),
    matching: find.text(count),
  ),
  findsOneWidget,
  reason: '$heading $word',
);

void main() {
  testWidgets('lists the next releases with their kind and day', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..premiere(
          'Films',
          'Dune',
          DateTime(2026, 11, 27),
          kind: CalendarDateKind.inCinemas,
          state: ItemState.unreleased,
        )
        ..premiere(
          'Films',
          'Heat',
          DateTime(2026, 11, 30),
          id: 2,
          state: ItemState.unreleased,
        )
        ..premiere(
          'Films',
          'Alien',
          DateTime(2026, 12, 5),
          id: 3,
          kind: CalendarDateKind.physicalRelease,
          state: ItemState.unreleased,
        )
        ..premiere('Films', 'Old One', DateTime(2026, 11, 20), id: 4),
    );

    expect(location(tester), '/service/${home.ids['Films']}');
    expect(find.text('Upcoming releases'), findsOneWidget);
    expect(inBlocks(find.text('Dune')), findsOneWidget);
    expect(inBlocks(find.text('Heat')), findsOneWidget);
    expect(inBlocks(find.text('Alien')), findsOneWidget);
    expect(inBlocks(find.text('Old One')), findsNothing);
    expect(find.textContaining('In cinemas, Tomorrow'), findsWidgets);
    expect(find.textContaining('Digital release, Mon 30'), findsWidgets);
    expect(find.textContaining('Physical release, Sat 5 Dec'), findsWidgets);
    expect(
      tester.getTopLeft(inBlocks(find.text('Dune'))).dx,
      lessThan(tester.getTopLeft(inBlocks(find.text('Heat'))).dx),
    );
    expect(
      tester.getTopLeft(inBlocks(find.text('Heat'))).dx,
      lessThan(tester.getTopLeft(inBlocks(find.text('Alien'))).dx),
    );
    await home.stop(tester);
  });

  testWidgets('reads each release as one sentence with its state word', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(
      tester,
      seed: (home) => home.premiere(
        'Films',
        'Dune',
        DateTime(2026, 11, 30),
        state: ItemState.unreleased,
      ),
    );

    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Dune, Digital release, Monday, November 30, 2026.*, Unreleased$',
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('says that nothing comes out, and nothing is new', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(find.text('Nothing coming up in the next 30 days.'), findsOneWidget);
    expect(find.text('Recently added'), findsNothing);
    expect(find.text('Nothing is in the queue.'), findsOneWidget);
    expect(find.text('No release has come out this week yet.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('counts the library with a word beside each number', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..movie(
          'Films',
          'One',
          state: ItemState.downloaded,
          hasFile: true,
          size: 2 * 1024 * 1024 * 1024,
        )
        ..movie('Films', 'Two', id: 2)
        ..movie('Films', 'Three', id: 3, state: ItemState.downloading)
        ..movie(
          'Films',
          'Four',
          id: 4,
          state: ItemState.unmonitored,
          monitored: false,
        ),
    );

    expect(find.text('Your movies'), findsOneWidget);
    _expectCount('Your movies', 'Movies', '4');
    _expectCount('Your movies', 'Monitored', '3');
    _expectCount('Your movies', 'On disk', '1');
    _expectCount('Your movies', 'Missing', '1');
    _expectCount('Your movies', 'Downloading', '1');
    expect(find.text('2.0 GiB in all'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('counts the releases of the week and says what is to come', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..premiere(
          'Films',
          'A',
          DateTime(2026, 11, 23),
          state: ItemState.downloaded,
        )
        ..premiere(
          'Films',
          'B',
          DateTime(2026, 11, 24),
          id: 2,
          state: ItemState.downloaded,
          kind: CalendarDateKind.physicalRelease,
        )
        ..premiere('Films', 'C', DateTime(2026, 11, 25), id: 3)
        ..premiere(
          'Films',
          'D',
          DateTime(2026, 11, 27),
          id: 4,
          state: ItemState.unreleased,
          kind: CalendarDateKind.inCinemas,
        ),
    );

    expect(find.text('This week'), findsOneWidget);
    expect(
      find.text('Downloaded 2 of 3 released this week, 66%.'),
      findsOneWidget,
    );
    expect(find.text('1 more release comes out this week.'), findsOneWidget);
    expect(find.text('In cinemas 1, digital 2, physical 1.'), findsOneWidget);
    for (final (word, count) in [
      ('Downloaded', '2'),
      ('Missing', '1'),
      ('Coming', '1'),
    ]) {
      _expectCount('This week', word, count);
    }
    await home.stop(tester);
  });

  testWidgets('counts the unmonitored releases of the week too', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..premiere(
          'Films',
          'A',
          DateTime(2026, 11, 23),
          state: ItemState.downloaded,
        )
        ..premiere('Films', 'B', DateTime(2026, 11, 24), id: 2)
        ..premiere(
          'Films',
          'C',
          DateTime(2026, 11, 24),
          id: 3,
          state: ItemState.unmonitored,
        )
        ..premiere(
          'Films',
          'D',
          DateTime(2026, 11, 25),
          id: 4,
          state: ItemState.unmonitored,
        )
        ..premiere(
          'Films',
          'E',
          DateTime(2026, 11, 27),
          id: 5,
          state: ItemState.unreleased,
        ),
    );

    expect(
      find.text('Downloaded 1 of 4 released this week, 25%.'),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('colours each part of the week bar for what it is', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        var id = 0;
        void add(int count, DateTime at, ItemState state) {
          for (var i = 0; i < count; i++) {
            home.premiere('Films', 'Movie ${++id}', at, id: id, state: state);
          }
        }

        add(1, DateTime(2026, 11, 24), ItemState.downloaded);
        add(2, DateTime(2026, 11, 24), ItemState.downloading);
        add(1, DateTime(2026, 11, 25), ItemState.needsAttention);
        add(1, DateTime(2026, 11, 27), ItemState.unreleased);
        add(2, DateTime(2026, 11, 28), ItemState.missing);
        add(4, DateTime(2026, 11, 25), ItemState.unmonitored);
        add(5, DateTime(2026, 11, 25), ItemState.missing);
      },
    );

    const colors = ItemStateColors.light;
    final segments = find.descendant(
      of: find.byKey(const ValueKey('movie-week-split-bar')),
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
        (1, colors.needsAttention.accent),
        (3, colors.unreleased.accent),
        (4, colors.unmonitored.accent),
        (5, colors.missing.accent),
      ],
    );
    await home.stop(tester);
  });

  testWidgets('reads the first day of the week from the display choice', (
    tester,
  ) async {
    final home = await _open(
      tester,
      display: const DisplayPreferences(firstWeekday: FirstWeekday.monday),
      seed: (home) => home
        ..premiere(
          'Films',
          'Sunday One',
          DateTime(2026, 11, 22),
          state: ItemState.downloaded,
        ),
    );

    expect(find.text('No release has come out this week yet.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('counts a release on a Sunday when the week starts there', (
    tester,
  ) async {
    final home = await _open(
      tester,
      display: const DisplayPreferences(firstWeekday: FirstWeekday.sunday),
      seed: (home) => home
        ..premiere(
          'Films',
          'Sunday One',
          DateTime(2026, 11, 22),
          state: ItemState.downloaded,
        ),
    );

    expect(
      find.text('Downloaded 1 of 1 released this week, 100%.'),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
    testWidgets('keeps the calm sentence of an attention row whole at 320 dp '
        'and $scale x text', (tester) async {
      final home = await _open(
        tester,
        size: const Size(320, 4000),
        textScale: scale,
        seed: (home) {
          home.server('Films').queue.items = [
            entry(
              1,
              'Blocked.Movie.2026.1080p',
              status: QueueStatus.completed,
              trackedState: TrackedState.importBlocked,
              severity: QueueSeverity.warning,
              messages: ['No files found are eligible for import'],
            ),
          ];
        },
      );

      final line = find.text('Needs a choice from you');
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

  testWidgets('lists the downloads that need attention above the rest', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        home.server('Films').queue.items = [
          entry(
            1,
            'Blocked.Movie.2026.1080p',
            status: QueueStatus.completed,
            trackedState: TrackedState.importBlocked,
            severity: QueueSeverity.warning,
          ),
          entry(2, 'Healthy.Movie.2026.1080p'),
          entry(
            3,
            'Pending.Movie.2026.1080p',
            status: QueueStatus.completed,
            trackedState: TrackedState.importPending,
          ),
        ];
      },
    );

    expect(find.text('Needs attention'), findsWidgets);
    final stuck = find.widgetWithText(ListTile, 'Blocked.Movie.2026.1080p');
    expect(stuck, findsOneWidget);
    expect(
      find.descendant(of: stuck, matching: find.text('Needs attention')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: stuck,
        matching: find.text('Needs a choice from you'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Import blocked'), findsNothing);
    expect(find.text('Healthy.Movie.2026.1080p'), findsOneWidget);
    expect(
      find.widgetWithText(ListTile, 'Healthy.Movie.2026.1080p'),
      findsNothing,
    );
    expect(
      find.widgetWithText(ListTile, 'Pending.Movie.2026.1080p'),
      findsNothing,
    );
    await tester.ensureVisible(stuck);
    await tester.tap(stuck);
    await tester.pumpAndSettle();
    expect(location(tester), '/instances/${home.ids['Films']}/queue/1');
    await home.stop(tester);
  });

  testWidgets('counts the errors of the server and opens its status', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home.server('Films').issues = const [
        HealthIssue(
          source: 'IndexerStatusCheck',
          level: HealthLevel.error,
          message: 'Indexers are unavailable',
        ),
        HealthIssue(
          source: 'DownloadClientCheck',
          level: HealthLevel.error,
          message: 'Download client is down',
        ),
        HealthIssue(
          source: 'UpdateCheck',
          level: HealthLevel.warning,
          message: 'New update available',
        ),
      ],
    );

    final row = find.widgetWithText(
      ListTile,
      '2 errors reported by the server',
    );
    expect(row, findsOneWidget);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(location(tester), '/services/${home.ids['Films']}/status');
    await home.stop(tester);
  });

  testWidgets('shows no block of attention when nothing needs it', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        home.server('Films').queue.items = [entry(1, 'Fine.Movie.2026')];
        home.server('Films').issues = const [
          HealthIssue(
            source: 'UpdateCheck',
            level: HealthLevel.warning,
            message: 'New update available',
          ),
        ];
      },
    );

    expect(find.textContaining('reported by the server'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Fine.Movie.2026'), findsNothing);
    expect(find.text('Fine.Movie.2026'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('shows the downloads that are under way, with progress', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) =>
          home.server('Films').queue.items = [entry(1, 'Dune.2026.1080p')],
    );

    expect(find.text('Downloading now'), findsOneWidget);
    expect(find.text('Dune.2026.1080p'), findsOneWidget);
    expect(find.textContaining('50%'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('a download names its movie and shows its poster', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home.server('Films').queue.items = [
        entry(
          1,
          'Dune.2021.1080p',
          movie: const QueueMovie(title: 'Dune', year: 2021),
        ),
        entry(2, 'Unmatched.2020.1080p'),
      ],
    );

    expect(find.text('Dune (2021)'), findsOneWidget);
    expect(find.text('Dune.2021.1080p'), findsOneWidget);
    expect(find.text('Unmatched.2020.1080p'), findsOneWidget);
    expect(find.byType(ArtworkThumbnail), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('shows the movies that arrived in the last days', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..imported('Films', 'Dune', DateTime(2026, 11, 26, 8))
        ..imported('Films', 'Long Ago', DateTime(2026, 11, 10, 8), id: 2),
    );

    expect(find.text('Recently added'), findsOneWidget);
    expect(railCard('Recently added', 'Dune'), findsOneWidget);
    expect(find.text('Long Ago'), findsNothing);
    expect(
      find.descendant(
        of: railCard('Recently added', 'Dune'),
        matching: find.text('Today'),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('leads to the missing movies and the queue', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home.server('Films').queue.items = [entry(1, 'One')],
    );

    expect(find.text('Downloading (1)'), findsOneWidget);
    await tester.tap(find.text('Missing movies'));
    await tester.pumpAndSettle();

    expect(location(tester), '/more/wanted');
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
    expect(find.text('Downloaded today'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Status'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Statistics'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Library'), findsOneWidget);
    expect(find.text('Open'), findsNothing);
    await openServiceMore(tester);
    expect(find.text('Open'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Library'), findsNothing);
    await home.stop(tester);
  });

  for (final (label, path, chip) in [
    ('Calendar', '/calendar', true),
    ('History', '/activity', false),
    ('Search and add', '/search', true),
  ]) {
    testWidgets('keeps the shortcut to $label', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => home.server('Films').queue.items = [],
      );

      if (!chip) await openServiceMore(tester);
      final row = chip
          ? find.byKey(ValueKey(('chip', label)))
          : find.widgetWithText(ListTile, label);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await step(tester);

      expect(location(tester), path);
      await home.stop(tester);
    });
  }

  testWidgets('a block that fails does not stop the others', (tester) async {
    final home = await _open(
      tester,
      seed: (home) {
        home.server('Films').queue.items = [entry(1, 'Still Downloading')];
        home.server('Films').failure = const ServerError(statusCode: 500);
      },
    );

    expect(find.text('Retry'), findsWidgets);
    expect(find.text('Still Downloading'), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Your movies'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('retries the counts alone', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home.server('Films').library.failure = const ServerError(
        statusCode: 500,
      ),
    );
    final reads = home.server('Films').library.listed;
    home.server('Films').library.failure = null;
    home.movie('Films', 'One');

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(home.server('Films').library.listed, reads + 1);
    expect(find.text('Retry'), findsNothing);
    _expectCount('Your movies', 'Movies', '1');
    await home.stop(tester);
  });

  testWidgets('reads each of the calendar ranges once on opening', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(home.server('Films').eventReads, 2);
    expect(home.server('Films').library.listed, 1);
    await home.stop(tester);
  });

  testWidgets('two instances each show only their own data', (tester) async {
    final home = await _open(
      tester,
      names: const ['Films', '4K'],
      seed: (home) {
        home
          ..premiere('Films', 'Film Release', DateTime(2026, 11, 27))
          ..premiere('4K', 'Fourk Release', DateTime(2026, 11, 28), id: 2)
          ..imported('Films', 'Film Import', DateTime(2026, 11, 26, 8))
          ..imported('4K', 'Fourk Import', DateTime(2026, 11, 26, 9), id: 2)
          ..movie('Films', 'Film Library')
          ..movie('4K', 'Fourk One', id: 2)
          ..movie('4K', 'Fourk Two', id: 3);
        home.server('Films').queue.items = [entry(1, 'Film.Download')];
        home.server('4K').queue.items = [entry(2, 'Fourk.Download')];
      },
    );

    expect(inBlocks(find.text('Film Release')), findsOneWidget);
    expect(railCard('Recently added', 'Film Import'), findsOneWidget);
    expect(find.text('Film.Download'), findsOneWidget);
    expect(find.text('Fourk Release'), findsNothing);
    expect(find.text('Fourk Import'), findsNothing);
    expect(find.text('Fourk.Download'), findsNothing);
    _expectCount('Your movies', 'Movies', '1');
    expect(home.server('Films').eventReads, 2);
    expect(home.server('4K').eventReads, 1);
    expect(home.server('4K').library.listed, 0);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4K').first);
    await tester.pumpAndSettle();

    await openServiceDetails(tester);
    expect(inBlocks(find.text('Fourk Release')), findsOneWidget);
    expect(railCard('Recently added', 'Fourk Import'), findsOneWidget);
    expect(find.text('Fourk.Download'), findsOneWidget);
    expect(find.text('Film Release'), findsNothing);
    expect(find.text('Film.Download'), findsNothing);
    _expectCount('Your movies', 'Movies', '2');
    await home.stop(tester);
  });

  testWidgets('keeps the Status row of a server that reports its system', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home.server('Films').systemReports = true,
    );

    await openServiceMore(tester);
    final row = find.widgetWithText(ListTile, 'Status');
    expect(row, findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Status'), findsNothing);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(location(tester), '/services/${home.ids['Films']}/status');
    await home.stop(tester);
  });

  testWidgets('offers a Statistics row among the shortcuts and opens it', (
    tester,
  ) async {
    final home = await _open(tester);

    await openServiceMore(tester);
    final row = find.widgetWithText(ListTile, 'Statistics');
    expect(row, findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Statistics'), findsNothing);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(location(tester), '/services/${home.ids['Films']}/statistics');
    await home.stop(tester);
  });

  testWidgets('has no Collections row for a server without them', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(find.widgetWithText(ListTile, 'Collections'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('offers a Collections row to a server that has them', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) =>
          home.server('Films').library = CollectionsLibrary(home.ids['Films']!),
    );

    await openServiceMore(tester);
    final row = find.widgetWithText(ListTile, 'Collections');
    expect(row, findsOneWidget);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    expect(find.byIcon(Icons.collections_bookmark_outlined), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('has no Status row when the server does not report its system', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(find.widgetWithText(ListTile, 'Status'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('counts every release date of one movie in the week', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..premiere(
          'Films',
          'Dune',
          DateTime(2026, 11, 23),
          kind: CalendarDateKind.inCinemas,
          state: ItemState.downloaded,
        )
        ..premiere(
          'Films',
          'Dune',
          DateTime(2026, 11, 25),
          state: ItemState.downloaded,
        )
        ..premiere(
          'Films',
          'Dune',
          DateTime(2026, 11, 26),
          kind: CalendarDateKind.physicalRelease,
          state: ItemState.downloaded,
        ),
    );

    expect(
      find.text('Downloaded 3 of 3 released this week, 100%.'),
      findsOneWidget,
    );
    expect(find.text('In cinemas 1, digital 1, physical 1.'), findsOneWidget);
    _expectCount('This week', 'Downloaded', '3');
    await home.stop(tester);
  });

  testWidgets('a release is still to come until midnight and missing after', (
    tester,
  ) async {
    final before = await _open(
      tester,
      now: DateTime(2026, 11, 26, 23, 59, 30),
      seed: (home) => home.premiere('Films', 'Dune', DateTime(2026, 11, 27)),
    );
    expect(find.text('No release has come out this week yet.'), findsOneWidget);
    expect(find.text('1 more release comes out this week.'), findsOneWidget);
    _expectCount('This week', 'Coming', '1');
    await before.stop(tester);

    final after = await _open(
      tester,
      now: DateTime(2026, 11, 27, 0, 0, 30),
      seed: (home) => home.premiere('Films', 'Dune', DateTime(2026, 11, 27)),
    );
    expect(
      find.text('Downloaded 0 of 1 released this week, 0%.'),
      findsOneWidget,
    );
    expect(find.text('1 more release comes out this week.'), findsNothing);
    _expectCount('This week', 'Missing', '1');
    await after.stop(tester);
  });

  testWidgets('counts 10000 movies in good time', (tester) async {
    final watch = Stopwatch()..start();
    final home = await _open(
      tester,
      size: const Size(400, 3600),
      seed: (home) {
        for (var i = 0; i < 10000; i++) {
          home.movie(
            'Films',
            'Movie $i',
            id: i + 1,
            state: i.isEven ? ItemState.downloaded : ItemState.missing,
            hasFile: i.isEven,
          );
        }
      },
    );

    _expectCount('Your movies', 'Movies', '10,000');
    _expectCount('Your movies', 'On disk', '5,000');
    _expectCount('Your movies', 'Missing', '5,000');
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
    await home.stop(tester);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    for (final (state, seed) in <(String, void Function(HomeHarness))>[
      ('empty', (home) {}),
      ('loading', (home) => home.server('Films').held = Completer<void>()),
      (
        'failed',
        (home) {
          home.server('Films').failure = const ServerError(statusCode: 500);
          home.server('Films').library.failure = const ServerError(
            statusCode: 500,
          );
        },
      ),
    ]) {
      testWidgets('is accessible when $state at 320dp and 200% text, $name', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        if (state == 'loading') {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        final semantics = tester.ensureSemantics();
        final home = await _open(
          tester,
          size: const Size(320, 568),
          textScale: 2,
          trueBlack: black,
          settled: state != 'loading',
          hold: state == 'loading' ? Completer<void>() : null,
          seed: seed,
        );

        expect(tester.takeException(), isNull);
        expect(
          Theme.of(tester.element(find.byType(Scaffold).first))
              .colorScheme
              .surface,
          black ? const Color(0xFF000000) : isNot(const Color(0xFF000000)),
        );
        if (state == 'loading') {
          for (
            var i = 0;
            i < 12 && find.byType(LinearProgressIndicator).evaluate().isEmpty;
            i++
          ) {
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -300),
            );
            await tester.pump();
          }
          expect(find.byType(LinearProgressIndicator), findsWidgets);
          await expectAccessible(tester);
        } else {
          await expectAccessibleThroughout(
            tester,
            scrollable: find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        semantics.dispose();
        home.server('Films').held?.complete();
        await tester.pump();
        await home.stop(tester);
      });
    }
  }

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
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
        trueBlack: black,
        seed: (home) {
          home
            ..premiere(
              'Films',
              'A very long title of a movie with a long second part',
              DateTime(2026, 11, 27),
              state: ItemState.unreleased,
              kind: CalendarDateKind.inCinemas,
            )
            ..premiere('Films', 'Missing One', DateTime(2026, 11, 25), id: 2)
            ..premiere(
              'Films',
              'Got It',
              DateTime(2026, 11, 24),
              id: 3,
              state: ItemState.downloaded,
            )
            ..imported('Films', 'Arrived Movie', DateTime(2026, 11, 26, 8))
            ..movie('Films', 'One', state: ItemState.downloaded, hasFile: true);
          home.server('Films').queue.items = [
            entry(1, 'Healthy.Movie.2026.1080p.WEB-DL'),
            entry(
              2,
              'Blocked.Movie.2026.1080p.WEB-DL',
              status: QueueStatus.completed,
              trackedState: TrackedState.importBlocked,
              severity: QueueSeverity.warning,
            ),
            entry(
              3,
              'A.Very.Long.Release.Name.Of.A.Film.2026.2160p.UHD.BluRay.x265',
              movie: const QueueMovie(
                title: 'A very long title of a movie with a long second part',
                year: 2026,
              ),
            ),
          ];
          home.server('Films').issues = const [
            HealthIssue(
              source: 'IndexerStatusCheck',
              level: HealthLevel.error,
              message: 'Indexers are unavailable',
            ),
          ];
        },
      );

      expect(tester.takeException(), isNull);
      expect(
        Theme.of(tester.element(find.byType(Scaffold).first))
            .colorScheme
            .surface,
        black ? const Color(0xFF000000) : isNot(const Color(0xFF000000)),
      );
      await tester.scrollUntilVisible(
        find.textContaining('A.Very.Long.Release.Name'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expectTextFits(find.textContaining('A very long title of a movie'));
      expectTextFits(find.textContaining('A.Very.Long.Release.Name'));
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
