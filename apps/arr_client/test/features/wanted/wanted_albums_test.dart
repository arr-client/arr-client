import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import 'support.dart';

const _lidarr = [
  WantedSort.releaseDate,
  WantedSort.title,
  WantedSort.artist,
  WantedSort.lastSearch,
];

Finder _sort(String order) => find.text('Sort: $order');

Future<void> _choose(WidgetTester tester, Finder button, String option) async {
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

FakeServer _lidarrServer(WantedHarness wanted, String name) =>
    wanted.server(name)
      ..controlled = true
      ..sorts = _lidarr
      ..monitorable = const {MediaKind.album};

Future<WantedHarness> _start(
  WidgetTester tester, {
  Size size = const Size(400, 800),
  List<String> names = const ['Music'],
}) => WantedHarness.start(tester, names: names, size: size);

Future<WantedHarness> _withThree(WidgetTester tester) async {
  final wanted = await _start(tester);
  _lidarrServer(wanted, 'Music').missing = [
    [
      wanted.album('Music', 1, title: 'One'),
      wanted.album('Music', 2, title: 'Two'),
      wanted.album('Music', 3, title: 'Three'),
    ],
  ];
  await wanted.pump(tester);
  await tester.tap(find.text('Select'));
  await tester.pump();
  return wanted;
}

void main() {
  group('the orders', () {
    testWidgets('are those of albums, from the title', (tester) async {
      final wanted = await _start(tester);
      final server = _lidarrServer(wanted, 'Music')
        ..missing = [
          [wanted.album('Music', 1)],
        ];
      await wanted.pump(tester);

      expect(_sort('Title, A to Z'), findsOneWidget);
      expect(find.text('Filter: Monitored'), findsOneWidget);
      expect(server.queries, [
        const WantedQuery(sort: WantedSort.title, ascending: true),
      ]);

      await tester.tap(_sort('Title, A to Z'));
      await tester.pumpAndSettle();
      for (final shown in [
        'Title, A to Z',
        'Title, Z to A',
        'Release date, newest first',
        'Release date, oldest first',
        'Artist, A to Z',
        'Artist, Z to A',
        'Last searched, longest ago first',
        'Last searched, most recent first',
      ]) {
        expect(find.text(shown), findsWidgets, reason: shown);
      }
      for (final hidden in [
        'Series, A to Z',
        'Air date, newest first',
        'In cinemas, newest first',
        'Added, newest first',
      ]) {
        expect(find.text(hidden), findsNothing, reason: hidden);
      }
      await wanted.stop(tester);
    });

    for (final (name, sort, ascending) in [
      ('Release date, newest first', WantedSort.releaseDate, false),
      ('Release date, oldest first', WantedSort.releaseDate, true),
      ('Artist, A to Z', WantedSort.artist, true),
      ('Artist, Z to A', WantedSort.artist, false),
      ('Last searched, most recent first', WantedSort.lastSearch, false),
      ('Title, Z to A', WantedSort.title, false),
    ]) {
      testWidgets('send $name', (tester) async {
        final wanted = await _start(tester);
        final server = _lidarrServer(wanted, 'Music')
          ..missing = [
            [wanted.album('Music', 1)],
          ];
        await wanted.pump(tester);

        await _choose(tester, _sort('Title, A to Z'), name);

        expect(_sort(name), findsOneWidget);
        expect(
          server.queries.last,
          WantedQuery(sort: sort, ascending: ascending),
        );
        await wanted.stop(tester);
      });
    }

    testWidgets('send the monitored filter', (tester) async {
      final wanted = await _start(tester);
      final server = _lidarrServer(wanted, 'Music')
        ..missing = [
          [wanted.album('Music', 1)],
        ];
      await wanted.pump(tester);

      await _choose(tester, find.text('Filter: Monitored'), 'Unmonitored');

      expect(find.text('Filter: Unmonitored'), findsOneWidget);
      expect(server.queries.last.monitored, isFalse);
      await wanted.stop(tester);
    });

    testWidgets('keep a stored order of series from an album service', (
      tester,
    ) async {
      final wanted = await _start(tester);
      final server = _lidarrServer(wanted, 'Music')
        ..missing = [
          [wanted.album('Music', 1)],
        ];
      final profile = await wanted.app.activeProfile;
      await wanted.app.services.preferences.saveWantedQuery(
        profile,
        const WantedQuery(sort: WantedSort.airDate),
      );
      await wanted.pump(tester);

      expect(_sort('Title, A to Z'), findsOneWidget);
      expect(
        server.queries,
        everyElement(
          const WantedQuery(sort: WantedSort.title, ascending: true),
        ),
      );
      await wanted.stop(tester);
    });

    testWidgets('name no series where an album service is listed', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Music', 'Shows']);
      _lidarrServer(wanted, 'Music').missing = [
        [wanted.album('Music', 1)],
      ];
      wanted.server('Shows')
        ..controlled = true
        ..missing = [
          [wanted.episode('Shows', 2)],
        ];
      await wanted.pump(tester);

      await tester.tap(find.textContaining('Sort:'));
      await tester.pumpAndSettle();

      expect(find.text('Artist, A to Z'), findsWidgets);
      expect(find.text('Air date, newest first'), findsWidgets);
      expect(find.text('Series, A to Z'), findsNothing);
      await wanted.stop(tester);
    });
  });

  group('a row', () {
    testWidgets('names the artist and album, with the release date', (
      tester,
    ) async {
      final wanted = await _start(tester, size: const Size(400, 2000));
      _lidarrServer(wanted, 'Music').missing = [
        [
          wanted.album(
            'Music',
            1,
            title: 'Dummy',
            artist: 'Portishead',
            releaseDate: DateTime(1994, 8, 22),
          ),
          wanted.album(
            'Music',
            2,
            title: 'Soon',
            artist: 'Someone',
            releaseDate: DateTime.now().add(const Duration(days: 40)),
          ),
          wanted.album('Music', 3, title: 'Undated', artist: 'Nobody'),
        ],
      ];
      await wanted.pump(tester);

      expect(find.text('Dummy'), findsOneWidget);
      expect(find.text('Portishead'), findsOneWidget);
      expect(find.text('Release: 22 Aug 1994'), findsOneWidget);
      expect(find.textContaining('Upcoming Release: '), findsOneWidget);
      expect(find.text('1994'), findsNothing);
      expect(find.text('Nobody'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('says when an album was last searched', (tester) async {
      final wanted = await _start(tester, size: const Size(400, 2000));
      final now = DateTime.now().toUtc();
      _lidarrServer(wanted, 'Music').missing = [
        [
          wanted.album('Music', 1, title: 'Never'),
          wanted.album(
            'Music',
            2,
            title: 'Days',
            lastSearchTime: now.subtract(const Duration(days: 2, hours: 1)),
          ),
          wanted.album(
            'Music',
            3,
            title: 'Hours',
            lastSearchTime: now.subtract(const Duration(hours: 5)),
          ),
        ],
      ];
      await wanted.pump(tester);

      expect(find.text('Never searched'), findsOneWidget);
      expect(find.text('Last searched 2 days ago'), findsOneWidget);
      expect(find.text('Last searched 5 hours ago'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('offers search and monitoring to the screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final wanted = await _start(tester);
      final server = _lidarrServer(wanted, 'Music')
        ..missing = [
          [wanted.album('Music', 1, title: 'One', artist: 'Band')],
        ];
      await wanted.pump(tester);

      final actions = tester
          .getSemantics(find.text('One'))
          .getSemanticsData()
          .customSemanticsActionIds!
          .map((id) => CustomSemanticsAction.getAction(id)!.label)
          .toList();
      expect(actions, ['Search for Band - One', 'Unmonitor Band - One']);

      final node = find.semantics.byPredicate(
        (node) =>
            node.label.contains('One') &&
            (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
                false),
      );
      tester.semantics.performAction(
        node,
        SemanticsAction.customAction,
        args: CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: 'Unmonitor Band - One'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unmonitor 1 album?'), findsOneWidget);
      expect(server.monitoring, isEmpty);
      await tester.tap(find.text('Unmonitor 1 album'));
      await tester.pumpAndSettle();

      expect(server.monitoring, ['unmonitor 1']);
      await wanted.stop(tester);
      semantics.dispose();
    });
  });

  group('monitoring the selected albums', () {
    testWidgets('unmonitors what the monitored list shows', (tester) async {
      final wanted = await _withThree(tester);
      final server = wanted.server('Music');
      await tester.tap(find.text('One'));
      await tester.tap(find.text('Three'));
      await tester.pump();
      expect(find.text('Monitor selected'), findsNothing);

      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      expect(find.text('Unmonitor 2 albums?'), findsOneWidget);
      expect(find.text('2 items on Music'), findsOneWidget);
      expect(
        find.textContaining('The server stops looking for these albums'),
        findsOneWidget,
      );
      expect(server.monitoring, isEmpty);
      final reads = server.reads.length;

      await tester.tap(find.text('Unmonitor 2 albums'));
      await tester.pumpAndSettle();

      expect(server.monitoring, ['unmonitor 1,3']);
      expect(find.text('Music no longer monitors 2 albums.'), findsOneWidget);
      expect(find.text('2 selected'), findsNothing);
      expect(server.reads.length, greaterThan(reads));
      await wanted.stop(tester);
    });

    testWidgets('monitors what the unmonitored list shows', (tester) async {
      final wanted = await _start(tester);
      final server = _lidarrServer(wanted, 'Music')
        ..missing = [
          [wanted.album('Music', 7, title: 'Seven', monitored: false)],
        ];
      await wanted.pump(tester);
      await _choose(tester, find.text('Filter: Monitored'), 'Unmonitored');
      await tester.tap(find.text('Select'));
      await tester.pump();
      await tester.tap(find.text('Seven'));
      await tester.pump();

      await tester.tap(find.text('Monitor selected'));
      await tester.pumpAndSettle();
      expect(find.text('Monitor 1 album?'), findsOneWidget);
      expect(
        find.textContaining('The server will look for these albums again'),
        findsOneWidget,
      );
      await tester.tap(find.text('Monitor 1 album'));
      await tester.pumpAndSettle();

      expect(server.monitoring, ['monitor 7']);
      expect(find.text('Music now monitors 1 album.'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('sends nothing when it is not confirmed', (tester) async {
      final wanted = await _withThree(tester);
      final server = wanted.server('Music');
      await tester.tap(find.text('Two'));
      await tester.pump();

      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();

      expect(server.monitoring, isEmpty);
      expect(find.text('1 selected'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('cannot be sent twice while the server answers', (
      tester,
    ) async {
      final wanted = await _withThree(tester);
      final server = wanted.server('Music')..changing = Completer<void>();
      await tester.tap(find.text('Two'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor 1 album'));
      await step(tester);

      final bar = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Unmonitor selected'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(bar.onPressed, isNull);
      server.changing!.complete();
      await tester.pumpAndSettle();
      expect(server.monitoring, hasLength(1));
      await wanted.stop(tester);
    });

    testWidgets('reads the list again when the outcome is unknown', (
      tester,
    ) async {
      final wanted = await _withThree(tester);
      final server = wanted.server('Music')
        ..monitorAnswer = const Err(OutcomeUnknown());
      await tester.tap(find.text('Two'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      final reads = server.reads.length;
      await tester.tap(find.text('Unmonitor 1 album'));
      await tester.pumpAndSettle();

      expect(server.monitoring, hasLength(1));
      expect(server.reads.length, greaterThan(reads));
      expect(
        find.textContaining('Music did not change monitoring'),
        findsOneWidget,
      );
      await wanted.stop(tester);
    });

    testWidgets('says why the server did not change it, and does not retry', (
      tester,
    ) async {
      final wanted = await _withThree(tester);
      final server = wanted.server('Music')
        ..monitorAnswer = const Err(Unreachable());
      await tester.tap(find.text('Two'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor 1 album'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Music did not change monitoring'),
        findsOneWidget,
      );
      expect(server.monitoring, hasLength(1));
      await wanted.stop(tester);
    });
  });

  group('accessibility', () {
    for (final trueBlack in [false, true]) {
      testWidgets('fits 320 dp at 200% text with every control labelled'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final wanted = await _start(tester, size: const Size(320, 640));
        final now = DateTime.now().toUtc();
        _lidarrServer(wanted, 'Music')
          ..missing = [
            [
              wanted.album(
                'Music',
                1,
                title: 'An album with a very long title that has to wrap',
                artist: 'An artist with an equally long name to wrap',
                releaseDate: DateTime(2008, 4, 8),
                lastSearchTime: now.subtract(const Duration(days: 3)),
              ),
              wanted.album('Music', 2),
            ],
          ]
          ..cutoff = [
            [wanted.album('Music', 3, state: ItemState.downloaded)],
          ];
        await wanted.pump(tester, textScale: 2, trueBlack: trueBlack);
        expect(tester.takeException(), isNull);
        expectTextFits(find.textContaining('very long title'));
        expectTextFits(find.textContaining('equally long name'));
        await expectAccessibleThroughout(tester);

        await tester.tap(find.textContaining('Sort:'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectAccessible(tester);
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Select'));
        await tester.tap(find.text('Select'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Album 2'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .last,
        );
        await tester.tap(find.text('Album 2'));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView).last, const Offset(0, 2000));
        await tester.pumpAndSettle();
        expect(find.text('Unmonitor selected'), findsOneWidget);
        await expectAccessibleThroughout(tester);

        await tester.tap(find.text('Unmonitor selected'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectAccessible(tester);
        semantics.dispose();
        await wanted.stop(tester);
      });
    }
  });
}
