import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

const _common = [
  WantedSort.title,
  WantedSort.inCinemas,
  WantedSort.digitalRelease,
  WantedSort.physicalRelease,
];

Finder _sort(String order) => find.text('Sort: $order');

Finder _filter(String shown) => find.text('Filter: $shown');

Future<void> _choose(WidgetTester tester, Finder button, String option) async {
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

FakeServer _radarr(
  WantedHarness wanted,
  String name, {
  List<WantedSort> sorts = const [..._common, WantedSort.lastSearch],
}) => wanted.server(name)
  ..controlled = true
  ..sorts = sorts
  ..monitorable = const {MediaKind.movie};

Future<WantedHarness> _start(
  WidgetTester tester, {
  Size size = const Size(400, 800),
  List<String> names = const ['Films'],
}) => WantedHarness.start(tester, names: names, size: size);

Future<WantedHarness> _withThree(
  WidgetTester tester, {
  Size size = const Size(400, 800),
}) async {
  final wanted = await _start(tester, size: size);
  _radarr(wanted, 'Films').missing = [
    [
      wanted.movie('Films', 1, title: 'One'),
      wanted.movie('Films', 2, title: 'Two'),
      wanted.movie('Films', 3, title: 'Three'),
    ],
  ];
  await wanted.pump(tester);
  await tester.tap(find.text('Select'));
  await tester.pump();
  return wanted;
}

void main() {
  group('the orders', () {
    testWidgets('are those of movies, from the title', (tester) async {
      final wanted = await _start(tester);
      final server = _radarr(wanted, 'Films')
        ..missing = [
          [wanted.movie('Films', 1)],
        ];
      await wanted.pump(tester);

      expect(_sort('Title, A to Z'), findsOneWidget);
      expect(_filter('Monitored'), findsOneWidget);
      expect(server.queries, [
        const WantedQuery(sort: WantedSort.title, ascending: true),
      ]);

      await tester.tap(_sort('Title, A to Z'));
      await tester.pumpAndSettle();
      for (final shown in [
        'Title, A to Z',
        'Title, Z to A',
        'In cinemas, newest first',
        'In cinemas, oldest first',
        'Digital release, newest first',
        'Digital release, oldest first',
        'Physical release, newest first',
        'Physical release, oldest first',
        'Last searched, longest ago first',
        'Last searched, most recent first',
      ]) {
        expect(find.text(shown), findsWidgets, reason: shown);
      }
      for (final hidden in [
        'Series, A to Z',
        'Air date, newest first',
        'Added, newest first',
      ]) {
        expect(find.text(hidden), findsNothing, reason: hidden);
      }
      await wanted.stop(tester);
    });

    for (final (name, sort, ascending) in [
      ('In cinemas, oldest first', WantedSort.inCinemas, true),
      ('Digital release, newest first', WantedSort.digitalRelease, false),
      ('Physical release, oldest first', WantedSort.physicalRelease, true),
      ('Last searched, most recent first', WantedSort.lastSearch, false),
      ('Title, Z to A', WantedSort.title, false),
    ]) {
      testWidgets('send $name', (tester) async {
        final wanted = await _start(tester);
        final server = _radarr(wanted, 'Films')
          ..missing = [
            [wanted.movie('Films', 1)],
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

    testWidgets('are read again for the cutoff list as well', (tester) async {
      final wanted = await _start(tester);
      final server = _radarr(wanted, 'Films')
        ..missing = [
          [wanted.movie('Films', 1)],
        ]
        ..cutoff = [
          [wanted.movie('Films', 2, state: ItemState.downloaded)],
        ];
      await wanted.pump(tester);
      final before = server.queries.length;
      final beforeCutoff = server.cutoffQueries.length;

      await _choose(
        tester,
        _sort('Title, A to Z'),
        'Digital release, newest first',
      );
      await tester.tap(find.text('Cutoff unmet'));
      await tester.pumpAndSettle();

      expect(server.queries.length, before + 1);
      expect(server.cutoffQueries.length, beforeCutoff + 1);
      expect(
        server.queries.skip(before),
        everyElement(const WantedQuery(sort: WantedSort.digitalRelease)),
      );
      await wanted.stop(tester);
    });

    testWidgets('leave out last searched where the server cannot say', (
      tester,
    ) async {
      final wanted = await _start(tester);
      _radarr(
        wanted,
        'Films',
        sorts: const [..._common, WantedSort.added],
      ).missing = [
        [wanted.movie('Films', 1)],
      ];
      await wanted.pump(tester);

      await tester.tap(_sort('Title, A to Z'));
      await tester.pumpAndSettle();

      expect(find.text('Added, newest first'), findsWidgets);
      expect(find.text('Added, oldest first'), findsWidgets);
      expect(find.textContaining('Last searched'), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('keep a stored order of series from a movie service', (
      tester,
    ) async {
      final wanted = await _start(tester);
      final server = _radarr(wanted, 'Films')
        ..missing = [
          [wanted.movie('Films', 1)],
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

    testWidgets('name series where only episodes are listed', (tester) async {
      final wanted = await _start(tester, names: ['Shows']);
      wanted.server('Shows')
        ..controlled = true
        ..missing = [
          [wanted.episode('Shows', 1)],
        ];
      await wanted.pump(tester);

      expect(_sort('Air date, newest first'), findsOneWidget);
      await tester.tap(_sort('Air date, newest first'));
      await tester.pumpAndSettle();
      expect(find.text('Series, A to Z'), findsWidgets);
      expect(find.text('Title, A to Z'), findsNothing);
      expect(find.text('In cinemas, newest first'), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('are the union of a movie and a series service', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      _radarr(wanted, 'Films').missing = [
        [wanted.movie('Films', 1)],
      ];
      wanted.server('Shows')
        ..controlled = true
        ..missing = [
          [wanted.episode('Shows', 2)],
        ];
      await wanted.pump(tester);

      await tester.tap(find.textContaining('Sort:'));
      await tester.pumpAndSettle();

      expect(find.text('Title, A to Z'), findsWidgets);
      expect(find.text('Air date, newest first'), findsWidgets);
      expect(find.text('In cinemas, newest first'), findsWidgets);
      expect(find.text('Series, A to Z'), findsNothing);
      await wanted.stop(tester);
    });
  });

  group('a row', () {
    testWidgets('says when a movie was last searched', (tester) async {
      final wanted = await _start(tester, size: const Size(400, 2000));
      final now = DateTime.now().toUtc();
      _radarr(wanted, 'Films').missing = [
        [
          wanted.movie('Films', 1, title: 'Never'),
          wanted.movie(
            'Films',
            2,
            title: 'Days',
            lastSearchTime: now.subtract(const Duration(days: 2, hours: 1)),
          ),
          wanted.movie(
            'Films',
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

    testWidgets('does not say never where the server does not record it', (
      tester,
    ) async {
      final wanted = await _start(tester, size: const Size(400, 2000));
      final now = DateTime.now().toUtc();
      _radarr(wanted, 'Films', sorts: _common).missing = [
        [
          wanted.movie('Films', 1, title: 'Plain'),
          wanted.movie(
            'Films',
            2,
            title: 'Dated',
            lastSearchTime: now.subtract(const Duration(days: 3)),
          ),
        ],
      ];
      await wanted.pump(tester);

      expect(find.text('Never searched'), findsNothing);
      expect(find.text('Last searched 3 days ago'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('of a service that cannot be asked says nothing of it', (
      tester,
    ) async {
      final wanted = await _start(tester);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1)],
      ];
      await wanted.pump(tester);

      expect(find.text('Never searched'), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('offers monitoring to the screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final wanted = await _start(tester);
      final server = _radarr(wanted, 'Films')
        ..missing = [
          [wanted.movie('Films', 1, title: 'One')],
        ];
      await wanted.pump(tester);

      final node = find.semantics.byPredicate(
        (node) =>
            node.label.contains('One') &&
            (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
                false),
      );
      final actions = tester
          .getSemantics(find.text('One'))
          .getSemanticsData()
          .customSemanticsActionIds!
          .map((id) => CustomSemanticsAction.getAction(id)!.label)
          .toList();
      expect(actions, ['Search for One', 'Unmonitor One']);

      tester.semantics.performAction(
        node,
        SemanticsAction.customAction,
        args: CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: 'Unmonitor One'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unmonitor 1 movie?'), findsOneWidget);
      expect(server.monitoring, isEmpty);
      await tester.tap(find.text('Unmonitor 1 movie'));
      await tester.pumpAndSettle();

      expect(server.monitoring, ['unmonitor 1']);
      await wanted.stop(tester);
      semantics.dispose();
    });

    testWidgets('offers no monitoring where the service monitors episodes', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final wanted = await _start(tester);
      wanted.server('Films')
        ..controlled = true
        ..missing = [
          [wanted.movie('Films', 1, title: 'One')],
        ];
      await wanted.pump(tester);

      final actions = tester
          .getSemantics(find.text('One'))
          .getSemanticsData()
          .customSemanticsActionIds!
          .map((id) => CustomSemanticsAction.getAction(id)!.label)
          .toList();
      expect(actions, ['Search for One']);
      await wanted.stop(tester);
      semantics.dispose();
    });
  });

  group('monitoring the selected movies', () {
    testWidgets('unmonitors what the monitored list shows', (tester) async {
      final wanted = await _withThree(tester);
      final server = wanted.server('Films');
      await tester.tap(find.text('One'));
      await tester.tap(find.text('Three'));
      await tester.pump();
      expect(find.text('Monitor selected'), findsNothing);

      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      expect(find.text('Unmonitor 2 movies?'), findsOneWidget);
      expect(find.text('2 items on Films'), findsOneWidget);
      expect(
        find.textContaining('The server stops looking for these movies'),
        findsOneWidget,
      );
      expect(server.monitoring, isEmpty);
      final reads = server.reads.length;

      await tester.tap(find.text('Unmonitor 2 movies'));
      await tester.pumpAndSettle();

      expect(server.monitoring, ['unmonitor 1,3']);
      expect(find.text('Films no longer monitors 2 movies.'), findsOneWidget);
      expect(find.text('2 selected'), findsNothing);
      expect(server.reads.length, greaterThan(reads));
      await wanted.stop(tester);
    });

    testWidgets('monitors what the unmonitored list shows', (tester) async {
      final wanted = await _start(tester);
      final server = _radarr(wanted, 'Films')
        ..missing = [
          [wanted.movie('Films', 7, title: 'Seven', monitored: false)],
        ];
      await wanted.pump(tester);
      await _choose(tester, _filter('Monitored'), 'Unmonitored');
      expect(server.queries.last.monitored, isFalse);
      await tester.tap(find.text('Select'));
      await tester.pump();
      await tester.tap(find.text('Seven'));
      await tester.pump();
      expect(find.text('Unmonitor selected'), findsNothing);

      await tester.tap(find.text('Monitor selected'));
      await tester.pumpAndSettle();
      expect(find.text('Monitor 1 movie?'), findsOneWidget);
      expect(
        find.textContaining('The server will look for these movies again'),
        findsOneWidget,
      );
      await tester.tap(find.text('Monitor 1 movie'));
      await tester.pumpAndSettle();

      expect(server.monitoring, ['monitor 7']);
      expect(find.text('Films now monitors 1 movie.'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('sends nothing when it is not confirmed', (tester) async {
      final wanted = await _withThree(tester);
      final server = wanted.server('Films');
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
      final server = wanted.server('Films')..changing = Completer<void>();
      await tester.tap(find.text('Two'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor 1 movie'));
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

    testWidgets('says why the server did not change it, and does not retry', (
      tester,
    ) async {
      final wanted = await _withThree(tester);
      final server = wanted.server('Films')
        ..monitorAnswer = const Err(Unreachable());
      await tester.tap(find.text('Two'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor 1 movie'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Films did not change monitoring'),
        findsOneWidget,
      );
      expect(server.monitoring, hasLength(1));
      expect(find.text('1 selected'), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('reads the list again when the outcome is unknown', (
      tester,
    ) async {
      final wanted = await _withThree(tester);
      final server = wanted.server('Films')
        ..monitorAnswer = const Err(OutcomeUnknown());
      await tester.tap(find.text('Two'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      final reads = server.reads.length;
      await tester.tap(find.text('Unmonitor 1 movie'));
      await tester.pumpAndSettle();

      expect(server.monitoring, hasLength(1));
      expect(server.reads.length, greaterThan(reads));
      expect(
        find.textContaining('Films did not change monitoring'),
        findsOneWidget,
      );
      await wanted.stop(tester);
    });

    testWidgets('sends one request to each service and names them items', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      _radarr(wanted, 'Films').missing = [
        [wanted.movie('Films', 1, title: 'One')],
      ];
      wanted.server('Shows')
        ..controlled = true
        ..monitorAnswer = const Err(Unreachable())
        ..missing = [
          [wanted.episode('Shows', 6, title: 'Six')],
        ];
      await wanted.pump(tester);
      await tester.tap(find.text('Select'));
      await tester.pump();
      await tester.tap(find.text('One'));
      await tester.pump();
      await tester.tap(find.text('S01E06 · Six'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();

      expect(find.text('Unmonitor 2 items?'), findsOneWidget);
      await tester.tap(find.text('Unmonitor 2 items'));
      await tester.pumpAndSettle();

      expect(wanted.server('Films').monitoring, ['unmonitor 1']);
      expect(wanted.server('Shows').monitoring, ['unmonitor 6']);
      expect(
        find.textContaining('Films no longer monitors 1 movie.'),
        findsOne,
      );
      expect(find.textContaining('Shows did not change monitoring'), findsOne);
      await wanted.stop(tester);
    });

    testWidgets('lists a movie of a service that monitors episodes as not '
        'sent', (tester) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      wanted.server('Films')
        ..controlled = true
        ..missing = [
          [wanted.movie('Films', 1, title: 'One')],
        ];
      wanted.server('Shows')
        ..controlled = true
        ..missing = [
          [wanted.episode('Shows', 6, title: 'Six')],
        ];
      await wanted.pump(tester);
      await tester.tap(find.text('Select'));
      await tester.pump();
      await tester.tap(find.text('One'));
      await tester.pump();
      await tester.tap(find.text('S01E06 · Six'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();

      expect(find.text('Unmonitor 1 episode?'), findsOneWidget);
      expect(find.textContaining('1 item on Shows'), findsOneWidget);
      expect(find.textContaining('1 item not supported by Films'), findsOne);
      await tester.tap(find.text('Unmonitor 1 episode'));
      await tester.pumpAndSettle();

      expect(wanted.server('Films').monitoring, isEmpty);
      expect(wanted.server('Shows').monitoring, ['unmonitor 6']);
      expect(find.text('1 selected'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('keeps the selection of a service it did not send to', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      _radarr(wanted, 'Films').missing = [
        [wanted.movie('Films', 1, title: 'One')],
      ];
      wanted.server('Shows')
        ..controlled = true
        ..monitorable = const {MediaKind.episode}
        ..missing = [
          [wanted.episode('Shows', 6, title: 'Six')],
        ];
      await wanted.pump(tester);
      await tester.tap(find.text('Select'));
      await tester.pump();
      await tester.tap(find.text('One'));
      await tester.pump();
      await tester.tap(find.text('S01E06 · Six'));
      await tester.pump();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor 2 items'));
      await tester.pumpAndSettle();

      expect(find.text('2 selected'), findsNothing);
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
        _radarr(wanted, 'Films')
          ..missing = [
            [
              wanted.movie(
                'Films',
                1,
                title: 'A very long film title that has to wrap',
                lastSearchTime: now.subtract(const Duration(days: 3)),
              ),
              wanted.movie('Films', 2),
            ],
          ]
          ..cutoff = [
            [wanted.movie('Films', 3, state: ItemState.downloaded)],
          ];
        await wanted.pump(tester, textScale: 2, trueBlack: trueBlack);
        expect(tester.takeException(), isNull);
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
          find.text('Film 2'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .last,
        );
        await tester.tap(find.text('Film 2'));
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
