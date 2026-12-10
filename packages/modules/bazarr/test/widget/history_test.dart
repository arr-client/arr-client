import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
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
    ProviderScope(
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
    expect(find.byIcon(Icons.block), findsOneWidget);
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

  testWidgets('keeps the time as Bazarr gave it', (tester) async {
    await _history(tester);

    final record = records('movies_history').first;
    expect(find.textContaining(record['timestamp']! as String), findsWidgets);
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
