import 'dart:async';

import 'package:arr_client/features/wanted/wanted_monitor.dart';
import 'package:arr_client/features/wanted/wanted_view.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

Finder _sort(String order) => find.text('Sort: $order');

Finder _filter(String shown) => find.text('Filter: $shown');

Future<void> _choose(WidgetTester tester, Finder button, String option) async {
  await openOptions(tester);
  expect(button, findsOneWidget);
  await tester.ensureVisible(find.text(option).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<WantedHarness> _start(
  WidgetTester tester, {
  bool controlled = true,
  Size size = const Size(400, 800),
  List<String> names = const ['Shows'],
}) async {
  final wanted = await WantedHarness.start(tester, names: names, size: size);
  for (final name in names) {
    wanted.server(name).controlled = controlled;
  }
  return wanted;
}

void main() {
  testWidgets('a service that cannot be asked offers no order or filter', (
    tester,
  ) async {
    final wanted = await _start(tester, controlled: false, names: ['Films']);
    wanted.server('Films').missing = [
      [wanted.movie('Films', 1)],
    ];
    await wanted.pump(tester);

    await openOptions(tester);
    expect(find.textContaining('Sort:'), findsNothing);
    expect(find.textContaining('Filter:'), findsNothing);
    expect(find.text('Film 1'), findsOneWidget);

    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.text('Monitor selected'), findsNothing);
    expect(find.text('Unmonitor selected'), findsNothing);
    await wanted.stop(tester);
  });

  testWidgets('starts as Sonarr does: newest first, monitored', (tester) async {
    final wanted = await _start(tester);
    final server = wanted.server('Shows')
      ..missing = [
        [wanted.episode('Shows', 1)],
      ];
    await wanted.pump(tester);

    await openOptions(tester);
    expect(_sort('Air date, newest first'), findsOneWidget);
    expect(_filter('Monitored'), findsOneWidget);
    expect(server.queries, [const WantedQuery()]);
    await wanted.stop(tester);
  });

  testWidgets('sorts by series, air date and last search, either way', (
    tester,
  ) async {
    final wanted = await _start(tester);
    final server = wanted.server('Shows')
      ..missing = [
        [wanted.episode('Shows', 1)],
      ];
    await wanted.pump(tester);

    await _choose(
      tester,
      _sort('Air date, newest first'),
      'Last searched, longest ago first',
    );
    await expectInOptions(
      tester,
      _sort('Last searched, longest ago first'),
      findsOneWidget,
    );
    expect(
      server.queries.last,
      const WantedQuery(sort: WantedSort.lastSearch, ascending: true),
    );

    await _choose(
      tester,
      _sort('Last searched, longest ago first'),
      'Series, Z to A',
    );
    expect(server.queries.last, const WantedQuery(sort: WantedSort.title));

    await _choose(tester, _sort('Series, Z to A'), 'Air date, oldest first');
    expect(
      server.queries.last,
      const WantedQuery(sort: WantedSort.airDate, ascending: true),
    );
    expect(find.text('The Show'), findsOneWidget);
    await wanted.stop(tester);
  });

  testWidgets('says in the menu which order is in use', (tester) async {
    final semantics = tester.ensureSemantics();
    final wanted = await _start(tester);
    wanted.server('Shows').missing = [
      [wanted.episode('Shows', 1)],
    ];
    await wanted.pump(tester);

    await openOptions(tester);
    await tester.tap(_sort('Air date, newest first'));
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel('Air date, newest first, Chosen'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Series, A to Z'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Air date, newest first'),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Series, A to Z'),
        matching: find.byIcon(Icons.check),
      ),
      findsNothing,
    );
    semantics.dispose();
    await wanted.stop(tester);
  });

  testWidgets('both lists are read again in the new order', (tester) async {
    final wanted = await _start(tester);
    final server = wanted.server('Shows')
      ..missing = [
        [wanted.episode('Shows', 1)],
      ]
      ..cutoff = [
        [wanted.episode('Shows', 2, state: ItemState.downloaded)],
      ];
    await wanted.pump(tester);
    final before = server.queries.length;
    final beforeCutoff = server.cutoffQueries.length;

    await _choose(tester, _sort('Air date, newest first'), 'Series, A to Z');

    await tester.tap(find.text('Could look better'));
    await tester.pumpAndSettle();

    expect(server.queries.length, before + 1);
    expect(server.cutoffQueries.length, beforeCutoff + 1);
    expect(
      server.queries.skip(before),
      everyElement(const WantedQuery(sort: WantedSort.title, ascending: true)),
    );
    await wanted.stop(tester);
  });

  testWidgets('the order and the filter are kept for the profile', (
    tester,
  ) async {
    final wanted = await _start(tester);
    wanted.server('Shows').missing = [
      [wanted.episode('Shows', 1)],
    ];
    final preferences = wanted.app.services.preferences;
    final first = await wanted.app.activeProfile;
    final second = await wanted.app.addProfile('Other');
    await wanted.pump(tester);

    await _choose(
      tester,
      _sort('Air date, newest first'),
      'Last searched, most recent first',
    );
    await _choose(tester, _filter('Monitored'), 'Unmonitored');

    const left = WantedQuery(sort: WantedSort.lastSearch, monitored: false);
    expect(await preferences.wantedQuery(first), left);
    expect(await preferences.wantedQuery(second), const WantedQuery());

    final server = wanted.server('Shows');
    server.queries.clear();
    await tester.pumpWidget(const SizedBox());
    await wanted.pump(tester);
    await openOptions(tester);
    expect(_sort('Last searched, most recent first'), findsOneWidget);
    expect(_filter('Unmonitored'), findsOneWidget);
    expect(server.queries, everyElement(left));
    expect(server.queries, isNotEmpty);
    await wanted.stop(tester);
  });

  testWidgets('the filter is in the name of its button', (tester) async {
    final wanted = await _start(tester);
    final server = wanted.server('Shows')
      ..missing = [
        [wanted.episode('Shows', 1)],
      ];
    await wanted.pump(tester);

    await _choose(tester, _filter('Monitored'), 'Unmonitored');

    await openOptions(tester);
    expect(_filter('Unmonitored'), findsOneWidget);
    expect(_filter('Monitored'), findsNothing);
    expect(server.queries.last.monitored, isFalse);
    await wanted.stop(tester);
  });

  group('a row', () {
    testWidgets('says when it was last searched, or that it never was', (
      tester,
    ) async {
      final wanted = await _start(tester, size: const Size(400, 2000));
      final now = DateTime.now().toUtc();
      wanted.server('Shows').missing = [
        [
          wanted.episode('Shows', 1),
          wanted.episode(
            'Shows',
            2,
            lastSearchTime: now.subtract(const Duration(days: 2, hours: 1)),
          ),
          wanted.episode(
            'Shows',
            3,
            lastSearchTime: now.subtract(const Duration(hours: 5)),
          ),
          wanted.episode(
            'Shows',
            4,
            lastSearchTime: now.subtract(
              const Duration(minutes: 1, seconds: 5),
            ),
          ),
          wanted.episode(
            'Shows',
            5,
            lastSearchTime: now.subtract(const Duration(seconds: 5)),
          ),
        ],
      ];
      await wanted.pump(tester);

      expect(find.text('Never searched'), findsOneWidget);
      expect(find.text('Last searched 2 days ago'), findsOneWidget);
      expect(find.text('Last searched 5 hours ago'), findsOneWidget);
      expect(find.text('Last searched 1 minute ago'), findsOneWidget);
      expect(find.text('Last searched less than a minute ago'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('says the date and time it was last searched when relative '
        'dates are off', (tester) async {
      final wanted = await _start(tester, size: const Size(400, 2000));
      final searched = DateTime(2026, 3, 1, 15, 30);
      wanted.server('Shows').missing = [
        [
          wanted.episode('Shows', 1),
          wanted.episode('Shows', 2, lastSearchTime: searched.toUtc()),
        ],
      ];
      await wanted.pump(
        tester,
        display: const DisplayPreferences(relativeDates: false),
      );

      expect(find.text('Never searched'), findsOneWidget);
      expect(
        find.text('Last searched Sunday, March 1, 2026, 3:30 PM'),
        findsOneWidget,
      );
      expect(find.textContaining(' ago'), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('of the missing list has its air date and its state', (
      tester,
    ) async {
      final wanted = await _start(tester);
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 1)],
      ];
      await wanted.pump(tester);

      expect(find.textContaining(RegExp(r'[345] Mar')), findsOneWidget);
      expect(find.text('Not here yet'), findsOneWidget);
      final icon = tester.widget<Icon>(find.byIcon(Icons.error_outline));
      expect(icon.color, isNotNull);
      await wanted.stop(tester);
    });

    testWidgets('of the missing list has no footer word and says it aloud', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final wanted = await _start(tester);
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 1)],
      ];
      await wanted.pump(tester);

      final row = find.ancestor(
        of: find.text('S01E01 · Pilot'),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(of: row, matching: find.text('Missing')),
        findsNothing,
      );
      expect(tester.getSemantics(row).label, contains('Missing'));
      semantics.dispose();
      await wanted.stop(tester);
    });

    testWidgets('of the cutoff list has its quality and its cutoff', (
      tester,
    ) async {
      final wanted = await _start(tester);
      wanted.server('Shows').cutoff = [
        [
          wanted.episode(
            'Shows',
            1,
            state: ItemState.downloaded,
            quality: 'HDTV-720p',
            cutoff: 'Bluray-1080p',
          ),
          wanted.episode(
            'Shows',
            2,
            state: ItemState.downloaded,
            quality: 'SDTV',
          ),
        ],
      ];
      await wanted.pump(tester);
      await tester.tap(find.text('Could look better'));
      await tester.pumpAndSettle();

      expect(
        find.text('Quality HDTV-720p, cutoff Bluray-1080p'),
        findsOneWidget,
      );
      expect(find.text('SDTV'), findsOneWidget);
      expect(find.text('Downloaded'), findsNothing);
      await wanted.stop(tester);
    });
  });

  group('monitoring the selected', () {
    Future<WantedHarness> startWithTwo(
      WidgetTester tester, {
      Size size = const Size(400, 800),
    }) async {
      final wanted = await _start(tester, size: size);
      wanted.server('Shows').missing = [
        [
          wanted.episode('Shows', 1, title: 'One'),
          wanted.episode('Shows', 2, title: 'Two'),
          wanted.episode('Shows', 3, title: 'Three'),
        ],
      ];
      await wanted.pump(tester);
      await startSelecting(tester);
      return wanted;
    }

    testWidgets('unmonitors what the monitored list shows, naming the count', (
      tester,
    ) async {
      final wanted = await startWithTwo(tester);
      final server = wanted.server('Shows');
      await tester.tap(find.text('S01E01 · One'));
      await tester.tap(find.text('S01E03 · Three'));
      await tester.pump();
      expect(find.text('Monitor selected'), findsNothing);

      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      expect(find.text('Unmonitor 2 episodes?'), findsOneWidget);
      expect(find.text('2 items on Shows'), findsOneWidget);
      expect(server.monitoring, isEmpty);
      final reads = server.reads.length;

      await tester.tap(find.text('Unmonitor 2 episodes'));
      await tester.pumpAndSettle();

      expect(server.monitoring, ['unmonitor 1,3']);
      expect(find.text('Shows no longer monitors 2 episodes.'), findsOneWidget);
      expect(find.text('2 selected'), findsNothing);
      expect(server.reads.length, greaterThan(reads));
      await wanted.stop(tester);
    });

    testWidgets('monitors what the unmonitored list shows', (tester) async {
      final wanted = await _start(tester);
      final server = wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 7, monitored: false)],
        ];
      await wanted.pump(tester);
      await _choose(tester, _filter('Monitored'), 'Unmonitored');
      await startSelecting(tester);
      await tester.tap(find.text('S01E07 · Pilot'));
      await tester.pump();
      expect(find.text('Unmonitor selected'), findsNothing);

      await tester.tap(find.text('Monitor selected'));
      await tester.pumpAndSettle();
      expect(find.text('Monitor 1 episode?'), findsOneWidget);
      await tester.tap(find.text('Monitor 1 episode'));
      await tester.pumpAndSettle();

      expect(server.monitoring, ['monitor 7']);
      expect(find.text('Shows now monitors 1 episode.'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('sends nothing when it is not confirmed', (tester) async {
      final wanted = await startWithTwo(tester);
      final server = wanted.server('Shows');
      await tester.tap(find.text('S01E02 · Two'));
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
      final wanted = await startWithTwo(tester);
      final server = wanted.server('Shows')..changing = Completer<void>();
      await tester.tap(find.text('S01E02 · Two'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor 1 episode'));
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

    testWidgets('says why the server did not change it', (tester) async {
      final wanted = await startWithTwo(tester);
      final server = wanted.server('Shows')
        ..monitorAnswer = const Err(Unreachable());
      await tester.tap(find.text('S01E02 · Two'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor 1 episode'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Shows did not change monitoring'),
        findsOneWidget,
      );
      expect(server.monitoring, hasLength(1));
      await wanted.stop(tester);
    });

    testWidgets('lists a movie of a service that cannot as not sent', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester);
      wanted.server('Shows').controlled = true;
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1)],
      ];
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 3)],
      ];
      await wanted.pump(tester);
      await startSelecting(tester);
      await tester.tap(find.text('Film 1'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();

      expect(find.textContaining('1 item not supported by Films'), findsOne);
      expect(find.textContaining('Unmonitor 1 episode'), findsNothing);
      expect(wanted.server('Shows').monitoring, isEmpty);
      expect(find.text('1 selected'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('The Show'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      expect(find.text('Unmonitor 1 episode?'), findsOneWidget);
      expect(find.textContaining('1 item on Shows'), findsOneWidget);
      expect(find.textContaining('1 item not supported by Films'), findsOne);
      await wanted.stop(tester);
    });

    testWidgets('keeps the unsupported items selected after sending', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester);
      wanted.server('Shows').controlled = true;
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1)],
      ];
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 3)],
      ];
      await wanted.pump(tester);
      await startSelecting(tester);
      await tester.tap(find.text('Film 1'));
      await tester.pump();
      await tester.tap(find.text('The Show'));
      await tester.pump();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor 1 episode'));
      await tester.pumpAndSettle();

      expect(wanted.server('Shows').monitoring, ['unmonitor 3']);
      expect(wanted.server('Films').monitoring, isEmpty);
      expect(find.text('1 selected'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('never sends an episode to a service without controls', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester);
      wanted.server('Shows').controlled = true;
      wanted.server('Films').missing = [
        [wanted.episode('Films', 1, title: 'Uno')],
      ];
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 3, title: 'Tres')],
      ];
      await wanted.pump(tester);
      await startSelecting(tester);
      await tester.tap(find.text('S01E01 · Uno'));
      await tester.pump();
      await tester.tap(find.text('S01E03 · Tres'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();

      expect(find.text('Unmonitor 1 episode?'), findsOneWidget);
      expect(find.textContaining('1 item on Shows'), findsOneWidget);
      expect(find.textContaining('1 item not supported by Films'), findsOne);
      await tester.tap(find.text('Unmonitor 1 episode'));
      await tester.pumpAndSettle();

      expect(wanted.server('Shows').monitoring, ['unmonitor 3']);
      expect(wanted.server('Films').monitoring, isEmpty);
      expect(find.text('1 selected'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('reports only the items of services it sent to as sent', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      final five = wanted.episode('Films', 5, title: 'Five');
      final six = wanted.episode('Shows', 6, title: 'Six');
      wanted.server('Films').missing = [
        [five],
      ];
      wanted.server('Shows').missing = [
        [six],
      ];
      await wanted.pump(tester);
      final instances = wanted.app.services.registry.scope!.instances;
      ActiveInstance named(String name) =>
          instances.firstWhere((shown) => shown.instance.name == name);
      final films = named('Films');
      final shows = named('Shows');
      await wanted.app.services.profiles.deleteInstance(wanted.ids['Films']!);
      await wanted.app.services.registry.refresh();
      await tester.pump();
      expect(films.isCurrent, isFalse);

      final element = tester.element(find.byType(WantedView).first);
      final sent = <Set<ItemRef>>[];
      unawaited(
        monitorWanted(
          element,
          element as WidgetRef,
          [
            (instance: films, items: [five]),
            (instance: shows, items: [six]),
          ],
          monitored: false,
          onRefresh: (_) {},
          onSent: sent.add,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unmonitor 2 episodes'));
      await tester.pumpAndSettle();

      expect(wanted.server('Films').monitoring, isEmpty);
      expect(wanted.server('Shows').monitoring, ['unmonitor 6']);
      expect(sent.single, {six.ref});
      await wanted.stop(tester);
    });

    testWidgets('sends one request per service and reports each', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      wanted.server('Films')
        ..monitorAnswer = const Err(Unreachable())
        ..missing = [
          [wanted.episode('Films', 5, title: 'Five')],
        ];
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 6, title: 'Six')],
      ];
      await wanted.pump(tester);
      await startSelecting(tester);
      await tester.tap(find.text('S01E05 · Five'));
      await tester.pump();
      await tester.tap(find.text('S01E06 · Six'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();

      expect(find.text('Unmonitor 2 episodes?'), findsOneWidget);
      expect(find.textContaining('1 item on Films'), findsOneWidget);
      expect(find.textContaining('1 item on Shows'), findsOneWidget);
      await tester.tap(find.text('Unmonitor 2 episodes'));
      await tester.pumpAndSettle();

      expect(wanted.server('Films').monitoring, ['unmonitor 5']);
      expect(wanted.server('Shows').monitoring, ['unmonitor 6']);
      expect(
        find.textContaining('Shows no longer monitors 1 episode.'),
        findsOne,
      );
      expect(find.textContaining('Films did not change monitoring'), findsOne);
      await wanted.stop(tester);
    });

    testWidgets('reads a service again when its outcome is unknown', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      final films = wanted.server('Films')
        ..monitorAnswer = const Err(OutcomeUnknown())
        ..missing = [
          [wanted.episode('Films', 5, title: 'Five')],
        ];
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 6, title: 'Six')],
      ];
      await wanted.pump(tester);
      await startSelecting(tester);
      await tester.tap(find.text('S01E05 · Five'));
      await tester.pump();
      await tester.tap(find.text('S01E06 · Six'));
      await tester.pump();
      await tester.tap(find.text('Unmonitor selected'));
      await tester.pumpAndSettle();
      final reads = films.reads.length;
      await tester.tap(find.text('Unmonitor 2 episodes'));
      await tester.pumpAndSettle();

      expect(films.monitoring, hasLength(1));
      expect(films.reads.length, greaterThan(reads));
      expect(
        find.textContaining('Shows no longer monitors 1 episode.'),
        findsOne,
      );
      expect(find.textContaining('Films did not change monitoring'), findsOne);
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
        wanted.server('Shows')
          ..missing = [
            [
              wanted.episode(
                'Shows',
                1,
                title: 'A very long episode title that has to wrap',
                series: 'A series with a rather long name too',
                lastSearchTime: now.subtract(const Duration(days: 3)),
              ),
              wanted.episode('Shows', 2),
            ],
          ]
          ..cutoff = [
            [
              wanted.episode(
                'Shows',
                3,
                state: ItemState.downloaded,
                quality: 'WEBDL-1080p',
                cutoff: 'Bluray-2160p Remux',
              ),
            ],
          ];
        await wanted.pump(tester, textScale: 2, trueBlack: trueBlack);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);

        await openOptions(tester);
        await tester.tap(find.textContaining('Sort:'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectAccessible(tester);
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Could look better'));
        await tester.tap(find.text('Could look better'));
        await tester.pumpAndSettle();
        await expectAccessibleThroughout(tester);
        await startSelecting(tester);
        await tester.scrollUntilVisible(
          find.textContaining('Bluray-2160p Remux'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .last,
        );
        await tester.tap(find.textContaining('Bluray-2160p Remux'));
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(CustomScrollView).last,
          const Offset(0, 2000),
        );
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
