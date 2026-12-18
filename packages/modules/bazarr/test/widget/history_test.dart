import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _main = '/instances/$instanceId/bazarr/subtitles';
const _movie = '$_main/movies/1';

enum _Look { light, dark, trueBlack }

ThemeData _theme(_Look look) => switch (look) {
  _Look.light => ArrTheme.light(),
  _Look.dark => ArrTheme.dark(),
  _Look.trueBlack => ArrTheme.dark(trueBlack: true),
};

Future<Harness> _open(
  WidgetTester tester,
  String location, {
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(latest, server);
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: location,
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(
            context,
            harness.context,
            {...state.pathParameters, ...state.uri.queryParameters},
          ),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    DayClockScope(
      now: () => DateTime(2026, 12, 17, 12),
      child: ProviderScope(
        child: MaterialApp.router(
          theme: _theme(look),
          localizationsDelegates: const [
            BazarrLocalizations.delegate,
            ...uiLocalizationsDelegates,
          ],
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _history(WidgetTester tester, {FakeBazarr? server}) async {
  await _open(tester, _main, server: server);
  await _tap(tester, find.text('History'));
}

FakeBazarr _serving(List<Map<String, Object?>> data) {
  final server = FakeBazarr();
  server.routes['GET movies/history'] = jsonAnswer({
    'data': data,
    'total': data.length,
  });
  return server;
}

int _tiles() => find.byType(ListTile).evaluate().length;

void main() {
  testWidgets('shows every action with its words and an icon', (tester) async {
    await _history(tester);

    for (final word in const [
      'Deleted',
      'Downloaded',
      'Downloaded by hand',
      'Synchronized',
    ]) {
      expect(
        find.descendant(of: find.byType(ListTile), matching: find.text(word)),
        findsWidgets,
        reason: word,
      );
    }
    expect(find.byIcon(Icons.delete_outline), findsWidgets);
    expect(find.byIcon(Icons.download_outlined), findsWidgets);
    expect(find.byIcon(Icons.touch_app_outlined), findsWidgets);
    expect(find.byIcon(Icons.sync), findsWidgets);
  });

  testWidgets('shows the six known actions and others in words', (
    tester,
  ) async {
    final base = records('movies_history').first;
    final data = [
      for (final number in [3, 4, 6, 99])
        {...base, 'action': number, 'description': 'Said $number.'},
    ];
    await _history(tester, server: _serving(data));

    for (final word in const ['Upgraded', 'Uploaded', 'Translated', 'Other']) {
      expect(find.text(word), findsWidgets, reason: word);
    }
    expect(find.textContaining('Said 99.'), findsOneWidget);
  });

  testWidgets('tags blacklisted and upgradable events', (tester) async {
    final base = records('movies_history').first;
    final data = [
      {...base, 'blacklisted': true, 'upgradable': false},
      {...base, 'blacklisted': false, 'upgradable': true},
      {...base, 'blacklisted': false, 'upgradable': false},
    ];
    await _history(tester, server: _serving(data));

    expect(find.text('Blacklisted'), findsOneWidget);
    expect(find.text('Can be upgraded'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.byIcon(Icons.block),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.arrow_circle_up), findsOneWidget);
  });

  testWidgets('reads the state first for a screen reader', (tester) async {
    final base = records('movies_history').first;
    final data = [
      {...base, 'action': 1, 'blacklisted': true, 'upgradable': true},
    ];
    final handle = tester.ensureSemantics();
    await _history(tester, server: _serving(data));

    final label = tester.getSemantics(find.byType(ListTile).first).label;
    expect(label, startsWith('Downloaded, Blacklisted, Can be upgraded. '));
    expect(label, contains(base['title']! as String));
    handle.dispose();
  });

  testWidgets('filters the loaded events by action', (tester) async {
    await _history(tester);
    final all = _tiles();

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Deleted'));

    final wire = records('movies_history')
        .where((record) => record['action'] == 0)
        .length;
    expect(_tiles(), wire);
    expect(_tiles(), lessThan(all));

    await _tap(tester, find.widgetWithText(ChoiceChip, 'All actions'));
    expect(_tiles(), all);
  });

  testWidgets('filters by language and clears the filters', (tester) async {
    await _history(tester);
    final all = _tiles();

    await _tap(tester, find.text('Language'));
    await _tap(tester, find.widgetWithText(MenuItemButton, 'fr'));

    final wire = records('movies_history')
        .where((record) => (record['language']! as Map)['code2'] == 'fr')
        .length;
    expect(_tiles(), wire);
    expect(find.widgetWithText(TextButton, 'Language: fr'), findsOneWidget);

    await _tap(tester, find.text('Clear filters'));
    expect(_tiles(), all);
  });

  testWidgets('filters by provider', (tester) async {
    final data = records('movies_history');
    data[0]['provider'] = 'alpha';
    data[3]['provider'] = 'beta';
    await _history(tester, server: _serving(data));

    await _tap(tester, find.text('Provider'));
    await _tap(tester, find.widgetWithText(MenuItemButton, 'beta'));

    expect(_tiles(), 1);
    expect(find.widgetWithText(TextButton, 'Provider: beta'), findsOneWidget);
  });

  testWidgets('says plainly that no event matches when all are loaded', (
    tester,
  ) async {
    await _history(tester);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Synchronized'));
    await _tap(tester, find.text('Language'));
    await _tap(tester, find.widgetWithText(MenuItemButton, 'fr'));

    expect(_tiles(), 0);
    expect(find.text('No event matches the filters.'), findsOneWidget);
    expect(find.textContaining('Show more'), findsNothing);
  });

  testWidgets('says the filters cover only the loaded events', (tester) async {
    final server = FakeBazarr();
    server.routes['GET movies/history'] = jsonAnswer({
      'data': records('movies_history'),
      'total': 500,
    });
    await _history(tester, server: server);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Deleted'));

    expect(_tiles(), greaterThan(0));
    expect(
      find.text(
        'The filters cover only the events loaded so far. '
        'Show more to read older ones.',
      ),
      findsOneWidget,
    );
    expect(find.text('Show more'), findsOneWidget);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'All actions'));
    expect(find.textContaining('The filters cover only'), findsNothing);
  });

  testWidgets('has no partial note when every event is loaded', (tester) async {
    await _history(tester);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Deleted'));

    expect(_tiles(), greaterThan(0));
    expect(find.textContaining('The filters cover only'), findsNothing);
    expect(find.textContaining('Show more'), findsNothing);
  });

  testWidgets('says nothing loaded matches while older events wait', (
    tester,
  ) async {
    final data = records('movies_history');
    final server = FakeBazarr();
    server.routes['GET movies/history'] = jsonAnswer({
      'data': data,
      'total': 500,
    });
    await _history(tester, server: server);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Synchronized'));
    await _tap(tester, find.text('Language'));
    await _tap(tester, find.widgetWithText(MenuItemButton, 'fr'));

    expect(_tiles(), 0);
    expect(
      find.text('No loaded event matches. Show more to read older ones.'),
      findsOneWidget,
    );
    expect(find.text('Show more'), findsOneWidget);
  });

  group('day headings', () {
    Map<String, Object?> at(String? parsed, {bool blacklisted = false}) => {
      ...records('movies_history').first,
      'parsed_timestamp': parsed,
      'blacklisted': blacklisted,
    };

    Finder heading(String text) => find.byWidgetPredicate(
      (widget) => widget is DayHeading && widget.text.contains(text),
    );

    final week = [
      at('12/17/26 00:01:00', blacklisted: true),
      at('12/16/26 23:59:00'),
      at('12/16/26 10:00:00', blacklisted: true),
      at('12/16/26 09:00:00'),
      at('12/15/26 08:00:00'),
    ];

    testWidgets('puts each day under a heading with its counts', (
      tester,
    ) async {
      await _history(tester, server: _serving(week));

      expect(find.byType(DayHeading), findsNWidgets(3));
      expect(heading('Thursday, December 17, 2026'), findsOneWidget);
      expect(heading('Today'), findsNothing);
      expect(heading('Yesterday'), findsNothing);
      expect(heading('Wednesday, December 16, 2026'), findsOneWidget);
      expect(heading('Tuesday, December 15, 2026'), findsOneWidget);
      expect(find.text('1 event'), findsNWidgets(2));
      expect(find.text('3 events'), findsOneWidget);
      expect(find.text('1 blacklisted'), findsNWidgets(2));
      expect(find.byIcon(Icons.block), findsWidgets);
      expect(find.textContaining('failed'), findsNothing);
      expect(find.textContaining('loaded so far'), findsNothing);
    });

    testWidgets('a minute either side of midnight changes the heading', (
      tester,
    ) async {
      await _history(tester, server: _serving(week));

      expect(find.text('12:01 AM'), findsOneWidget);
      expect(find.text('11:59 PM'), findsOneWidget);
      final today = tester.getTopLeft(heading('December 17, 2026')).dy;
      final yesterday = tester.getTopLeft(heading('December 16, 2026')).dy;
      final first = tester.getTopLeft(find.text('12:01 AM')).dy;
      final second = tester.getTopLeft(find.text('11:59 PM')).dy;
      expect(today, lessThan(first));
      expect(first, lessThan(yesterday));
      expect(yesterday, lessThan(second));
    });

    testWidgets('rows show the time only, read with the full date', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _history(tester, server: _serving(week));

      final spoken = tester.widget<Text>(find.text('12:01 AM')).semanticsLabel;
      expect(spoken, contains('Thursday, December 17, 2026'));
      expect(find.textContaining('17/'), findsNothing);
      expect(find.textContaining('12/17/26'), findsNothing);
      semantics.dispose();
    });

    testWidgets('a time in another form keeps its text under its own heading', (
      tester,
    ) async {
      final data = [
        at('17/12/2026 00:01'),
        at('31/12/26 00:00:00'),
        at('12/32/26 00:00:00'),
        at(null),
        at('12/16/26 09:00:00'),
      ];
      await _history(tester, server: _serving(data));

      expect(heading('Date not given'), findsOneWidget);
      expect(find.text('4 events'), findsOneWidget);
      expect(find.text('Date not given'), findsOneWidget);
      expect(heading('December 16, 2026'), findsOneWidget);
      final stamp = records('movies_history').first['timestamp']! as String;
      expect(find.textContaining(stamp), findsWidgets);
    });

    testWidgets('a header for a screen reader and not a control', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _history(tester, server: _serving(week));

      final node = tester.getSemantics(heading('December 16, 2026'));
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isHeader, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      expect(node.label, contains('3 events'));
      expect(node.label, contains('1 blacklisted'));
      semantics.dispose();
    });

    testWidgets('counts are of the loaded events while older ones wait', (
      tester,
    ) async {
      final server = FakeBazarr();
      server.routes['GET movies/history'] = jsonAnswer({
        'data': week,
        'total': 500,
      });
      await _history(tester, server: server);

      expect(find.text('3 events loaded so far'), findsOneWidget);
      expect(find.text('1 event loaded so far'), findsNWidgets(2));
      expect(find.text('3 events'), findsNothing);
      expect(find.text('Show more'), findsOneWidget);
    });

    testWidgets('the counts follow the filter', (tester) async {
      final data = [
        for (final (index, record) in week.indexed)
          {...record, 'action': index.isEven ? 0 : 1},
      ];
      await _history(tester, server: _serving(data));
      expect(find.text('3 events'), findsOneWidget);

      await _tap(tester, find.widgetWithText(ChoiceChip, 'Deleted'));

      expect(_tiles(), 3);
      expect(find.byType(DayHeading), findsNWidgets(3));
      expect(find.text('1 event'), findsNWidgets(3));
      expect(find.text('2 events'), findsNothing);
      expect(find.text('1 blacklisted'), findsNWidgets(2));
    });

    testWidgets('the history on the title screen is not grouped', (
      tester,
    ) async {
      await _open(tester, _movie);
      expect(find.byType(DayHeading), findsNothing);
    });

    testWidgets('builds only the rows and headings near the screen', (
      tester,
    ) async {
      final many = [
        for (var day = 0; day < 40; day++)
          for (var event = 0; event < 5; event++)
            at(
              '${(11 - (day ~/ 28)).toString().padLeft(2, '0')}/'
              '${(28 - day % 28).toString().padLeft(2, '0')}/26 '
              '${(20 - event).toString().padLeft(2, '0')}:00:00',
              blacklisted: event == 0,
            ),
      ];
      await _history(tester, server: _serving(many));

      final built = find
          .byType(ListTile, skipOffstage: false)
          .evaluate()
          .length;
      final headings = find
          .byType(DayHeading, skipOffstage: false)
          .evaluate()
          .length;
      expect(built, greaterThan(0));
      expect(built, lessThan(40));
      expect(headings, lessThan(10));
    });

    for (final look in _Look.values) {
      testWidgets('fits 320 dp from 1.0 to 3.0 times text, ${look.name}', (
        tester,
      ) async {
        for (var scale = 1.0; scale <= 3.0; scale += 0.5) {
          await _open(
            tester,
            _main,
            server: _serving(week),
            size: const Size(320, 640),
            textScale: scale,
            look: look,
          );
          await _tap(tester, find.text('History'));
          expect(tester.takeException(), isNull, reason: 'scale $scale');
          for (
            var step = 0;
            step < 120 && find.byType(DayHeading).evaluate().isEmpty;
            step++
          ) {
            await tester.drag(
              find
                  .descendant(
                    of: find.byType(RefreshIndicator),
                    matching: find.byType(Scrollable),
                  )
                  .first,
              const Offset(0, -100),
            );
            await tester.pumpAndSettle();
          }
          expectTextFits(
            find.descendant(
              of: find.byType(DayHeading),
              matching: find.byType(RichText),
            ),
          );
        }
      });
    }
  });

  testWidgets('shows the last events on the title screen', (tester) async {
    final harness = await _open(tester, _movie);

    expect(find.text('Recent history'), findsOneWidget);
    final request = harness.server.requests.lastWhere(
      (request) => asked(request) == 'GET movies/history',
    );
    expect(queryOf(request)['radarrid'], '1');
    expect(find.byType(ListTile), findsWidgets);
    expect(find.text('Downloaded'), findsWidgets);
    expect(
      harness.server.requests.every(
        (request) => request.method == HttpMethod.get,
      ),
      isTrue,
    );
  });

  testWidgets('says a title has no history', (tester) async {
    final server = _serving([]);
    await _open(tester, _movie, server: server);

    expect(find.text('Bazarr has no history for this title.'), findsOneWidget);
  });

  testWidgets('says the history could not be read when the filter is ignored', (
    tester,
  ) async {
    final other = records('movies_history').where((r) => r['radarrId'] != 1);
    final server = _serving(other.toList());
    await _open(tester, _movie, server: server);

    expect(find.text('The history could not be read.'), findsOneWidget);
    expect(find.text('Bazarr has no history for this title.'), findsNothing);
  });

  testWidgets('says the title history could not be read', (tester) async {
    final server = FakeBazarr();
    server.routes['GET movies/history'] = failedAnswer(const Unreachable());
    await _open(tester, _movie, server: server);

    expect(find.text('The history could not be read.'), findsOneWidget);
    expect(find.text('Missing languages'), findsOneWidget);
  });

  for (final look in _Look.values) {
    testWidgets('fits 320 dp at 300% text, ${look.name}', (tester) async {
      final base = records('movies_history').first;
      final data = [
        {...base, 'action': 1, 'blacklisted': true, 'upgradable': true},
        ...records('movies_history'),
      ];
      data[1]['provider'] = 'alpha';
      await _open(
        tester,
        _main,
        server: _serving(data),
        size: const Size(320, 640),
        textScale: 3,
        look: look,
      );
      await _tap(tester, find.text('History'));
      expect(tester.takeException(), isNull);

      await _tap(tester, find.text('Provider'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('title history fits 320 dp at 300%, ${look.name}', (
      tester,
    ) async {
      await _open(
        tester,
        _movie,
        size: const Size(320, 640),
        textScale: 3,
        look: look,
      );

      await tester.scrollUntilVisible(
        find.text('Recent history'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Recent history'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
