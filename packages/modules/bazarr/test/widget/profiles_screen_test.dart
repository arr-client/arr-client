import 'dart:convert';

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _main = '/instances/$instanceId/bazarr/subtitles';
const _profiles = '$_main/profiles';
const _movie = '$_main/movies/3';
const _series = '$_main/series/1';
const _episode = '$_main/series/1/episodes/2';

const _password = 'PASSWORD0123456789abcdef';
const _token = 'TOKEN0123456789abcdef';

const _route = 'GET system/languages/profiles';

enum _Look { light, dark, trueBlack }

ThemeData _theme(_Look look) => switch (look) {
  _Look.light => ArrTheme.light(),
  _Look.dark => ArrTheme.dark(),
  _Look.trueBlack => ArrTheme.dark(trueBlack: true),
};

List<Object?> _wire() => jsonDecode(recorded('profiles')) as List<Object?>;

Map<String, Object?> _entry(String code, int id) => {
  'id': id,
  'language': code,
  'audio_exclude': 'False',
  'hi': 'False',
  'forced': 'False',
};

FakeBazarr _server([Object? profiles]) =>
    FakeBazarr()..routes[_route] = jsonAnswer(profiles ?? _wire());

Future<Harness> _open(
  WidgetTester tester,
  String location, {
  FakeBazarr? server,
  FakeCache? cache,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(latest, server ?? _server(), cache);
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

String _shown(WidgetTester tester) => [
  for (final element in find.byType(Text).evaluate())
    (element.widget as Text).data ?? '',
].join('\n');

void main() {
  testWidgets('lists each profile with its languages and what they mean', (
    tester,
  ) async {
    final harness = await _open(tester, _profiles);

    expect(harness.server.sent, contains(_route));
    expect(find.text('Language profiles'), findsOneWidget);
    expect(find.text('redacted-1'), findsOneWidget);
    expect(find.text('redacted-2'), findsOneWidget);
    expect(find.text('Languages Bazarr looks for'), findsNWidgets(2));
    expect(find.text('fr (hearing impaired)'), findsOneWidget);
    expect(find.text('en (forced)'), findsOneWidget);
    expect(
      find.text('Skipped when the audio is already in this language'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.hearing), findsOneWidget);
    expect(find.byIcon(Icons.outlined_flag), findsOneWidget);
    expect(find.byIcon(Icons.volume_off_outlined), findsOneWidget);
  });

  testWidgets('says the cutoff in words, with an icon', (tester) async {
    await _open(tester, _profiles);

    expect(
      find.text('No cutoff: Bazarr keeps looking for every language'),
      findsOneWidget,
    );
    expect(
      find.text('Cutoff: Bazarr stops looking once en is found'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.all_inclusive), findsOneWidget);
    expect(find.byIcon(Icons.flag_outlined), findsOneWidget);
  });

  testWidgets('says a cutoff of any language', (tester) async {
    final wire = _wire().cast<Map<String, Object?>>();
    wire.first['cutoff'] = 65535;
    await _open(tester, _profiles, server: _server(wire));

    expect(
      find.text(
        'Cutoff: Bazarr stops once any one of these languages is found',
      ),
      findsOneWidget,
    );
  });

  testWidgets('counts the movies and series that use each profile', (
    tester,
  ) async {
    final server = _server();
    final movies = records('movies');
    movies.last['profileId'] = 2;
    server.routes['GET movies'] = jsonAnswer({
      'data': movies,
      'total': movies.length,
    });
    await _open(tester, _profiles, server: server);

    expect(find.text('2 movies use it'), findsOneWidget);
    expect(find.text('1 movie uses it'), findsOneWidget);
    expect(find.text('2 series use it'), findsOneWidget);
    expect(find.text('No series use it'), findsOneWidget);
    expect(find.textContaining('Counted among'), findsNothing);
  });

  testWidgets('says the counts cover only the titles loaded', (tester) async {
    final server = _server();
    server.routes['GET series'] = jsonAnswer({
      'data': records('series'),
      'total': 120,
    });
    await _open(tester, _profiles, server: server);

    expect(
      find.text(
        'Counted among the 3 movies and 2 series loaded, not all of them.',
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('says when the titles cannot be read to count them', (
    tester,
  ) async {
    final server = _server()
      ..routes['GET movies'] = failedAnswer(const Unreachable());
    await _open(tester, _profiles, server: server);

    expect(
      find.text('The titles could not be read, so their use is not counted.'),
      findsNWidgets(2),
    );
    expect(find.text('redacted-1'), findsOneWidget);
  });

  testWidgets('says the profile first to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _profiles);

    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^redacted-2\. en\. Cutoff: Bazarr stops looking once en is found\. '
          r'No movies use it\. No series use it',
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('is read only', (tester) async {
    final harness = await _open(tester, _profiles);

    expect(find.textContaining('are changed in Bazarr'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(DropdownButton<Object?>), findsNothing);
    expect([
      for (final request in harness.server.requests)
        if (request.method != HttpMethod.get) request,
    ], isEmpty);
  });

  testWidgets('shows no secret and no word list, whatever is sent', (
    tester,
  ) async {
    final poisoned = [
      for (final record in _wire().cast<Map<String, Object?>>())
        {
          ...record,
          'mustContain': ['has $_password'],
          'mustNotContain': [_token],
          'tag': _token,
          'password': _password,
        },
    ];
    final semantics = tester.ensureSemantics();
    await _open(tester, _profiles, server: _server(poisoned));

    expect(_shown(tester), isNot(contains(_password)));
    expect(_shown(tester), isNot(contains(_token)));
    expect(find.bySemanticsLabel(RegExp('PASSWORD|TOKEN')), findsNothing);
    semantics.dispose();
  });

  testWidgets('says when Bazarr has no profiles', (tester) async {
    await _open(tester, _profiles, server: _server(<Object?>[]));

    expect(
      find.text(
        'Bazarr has no language profiles. It searches no title without one.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('offers a retry when the read fails and reads again', (
    tester,
  ) async {
    final server = _server()
      ..routes[_route] = failedAnswer(const Unreachable());
    final harness = await _open(tester, _profiles, server: server);

    expect(find.text('Retry'), findsOneWidget);
    server.routes[_route] = jsonAnswer(_wire());
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('redacted-1'), findsOneWidget);
    expect(harness.server.sent.where((r) => r == _route).length, 2);
  });

  testWidgets('keeps what was read when a refresh fails', (tester) async {
    final server = _server();
    await _open(tester, _profiles, server: server);

    server.routes[_route] = failedAnswer(const Unreachable());
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('redacted-1'), findsOneWidget);
  });

  testWidgets('opens from the Subtitles page', (tester) async {
    final harness = await _open(tester, _main);
    expect(harness.server.sent, isNot(contains(_route)));

    await tester.tap(find.byTooltip('See the language profiles'));
    await tester.pumpAndSettle();

    expect(find.text('Language profiles'), findsOneWidget);
    expect(find.text('redacted-1'), findsOneWidget);
  });

  testWidgets('names a movie\'s profile on its screen', (tester) async {
    final harness = await _open(tester, _movie);

    expect(find.text('Language profile: redacted-1'), findsOneWidget);
    expect(find.byIcon(Icons.translate), findsOneWidget);
    expect(harness.server.sent.where((r) => r == _route).length, 1);
  });

  testWidgets('names a series\' profile on its screen and its episodes', (
    tester,
  ) async {
    await _open(tester, _series);
    expect(find.text('Language profile: redacted-1'), findsOneWidget);

    await _open(tester, _episode);
    expect(find.text('Language profile: redacted-1'), findsOneWidget);
  });

  testWidgets('names the profile by its number when the names cannot be read', (
    tester,
  ) async {
    final server = _server()
      ..routes[_route] = failedAnswer(const Unreachable());
    await _open(tester, _movie, server: server);

    expect(
      find.text('Language profile 1 (name could not be read)'),
      findsOneWidget,
    );
  });

  testWidgets('names the profile by its number when none matches', (
    tester,
  ) async {
    await _open(tester, _movie, server: _server([_wire().last]));
    expect(find.text('Language profile: redacted-2'), findsNothing);
    expect(
      find.text('Language profile 1 (name could not be read)'),
      findsOneWidget,
    );
  });

  testWidgets('says a title with no profile is not searched, in orange', (
    tester,
  ) async {
    final server = _server()
      ..routes['GET series'] = jsonAnswer(fixture('series_no_profile'));
    await _open(tester, _series, server: server);

    final words = find.text(
      'No language profile: Bazarr does not search this title',
    );
    expect(words, findsOneWidget);
    expect(find.byIcon(Icons.block), findsOneWidget);
    expect(find.textContaining('Language profile: '), findsNothing);
    final box = find.ancestor(of: words, matching: find.byType(Material));
    expect(
      tester.widget<Material>(box.first).color,
      ItemStateColors.light.needsAttention.container,
    );
  });

  testWidgets('says nothing of a profile the server did not send', (
    tester,
  ) async {
    final server = _server();
    final movie = fixture('movie_3');
    for (final record
        in (movie['data']! as List<Object?>).cast<Map<String, Object?>>()) {
      record.remove('profileId');
    }
    server.routes['GET movies'] = jsonAnswer(movie);
    await _open(tester, _movie, server: server);

    expect(find.textContaining('Language profile'), findsNothing);
    expect(find.textContaining('No language profile'), findsNothing);
  });

  testWidgets('shows the profile of a series with no episodes', (tester) async {
    final server = _server()
      ..routes['GET episodes'] = jsonAnswer({'data': <Object?>[]});
    await _open(tester, _series, server: server);

    expect(find.text('Language profile: redacted-1'), findsOneWidget);
    expect(
      find.text('Bazarr lists no episodes for this series.'),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text('Language profile: redacted-1')).dy,
      lessThan(
        tester
            .getTopLeft(find.text('Bazarr lists no episodes for this series.'))
            .dy,
      ),
    );
  });

  testWidgets('shows the no profile notice of a series with no episodes', (
    tester,
  ) async {
    final server = _server()
      ..routes['GET series'] = jsonAnswer(fixture('series_no_profile'))
      ..routes['GET episodes'] = jsonAnswer({'data': <Object?>[]});
    await _open(tester, _series, server: server);

    expect(
      find.text('No language profile: Bazarr does not search this title'),
      findsOneWidget,
    );
    expect(
      find.text('Bazarr lists no episodes for this series.'),
      findsOneWidget,
    );
  });

  testWidgets('does not count from a list kept by an older build', (
    tester,
  ) async {
    final cache = FakeCache();
    for (final type in ['movie', 'episode']) {
      cache.documents['bazarr.browse.titles.$type'] = Cached(
        jsonEncode({
          'pages': 1,
          'total': 1,
          'titles': [
            {
              'id': 1,
              'title': 'Old',
              'year': null,
              'count': 0,
              'missing': <Object?>[],
              'files': null,
              'profile': true,
              'monitored': true,
              'aired': null,
            },
          ],
        }),
        fetchedAt: DateTime.utc(2026),
      );
    }
    final server = _server()
      ..routes['GET movies'] = failedAnswer(const Unreachable())
      ..routes['GET series'] = failedAnswer(const Unreachable());
    await _open(tester, _profiles, server: server, cache: cache);

    expect(find.textContaining('Not counted'), findsNWidgets(2));
    expect(find.textContaining('use it'), findsNothing);
    expect(find.textContaining('No movies'), findsNothing);
    expect(find.text('redacted-1'), findsOneWidget);
  });

  testWidgets('shows no profile line for a title kept by an older build', (
    tester,
  ) async {
    final server = _server()
      ..routes['GET movies'] = jsonAnswer({
        'data': [
          for (final record in records('movies'))
            {...record}..remove('profileId'),
        ],
        'total': 3,
      });
    await _open(tester, _movie, server: server);

    expect(find.textContaining('Language profile'), findsNothing);
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('reaches every Subtitles button at 320 dp, $scale text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, _main, size: const Size(320, 640), textScale: scale);

      for (final (tooltip, icon) in [
        ('See the providers', Icons.dns_outlined),
        ('See the language profiles', Icons.translate),
      ]) {
        final button = find.widgetWithIcon(IconButton, icon);
        expect(button, findsOneWidget);
        expect(tester.widget<IconButton>(button).tooltip, tooltip);
        expect(find.byTooltip(tooltip), findsOneWidget);
        final box = tester.getRect(button);
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(320));
        expect(box.width, greaterThanOrEqualTo(48));
        expect(box.height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }

  for (final look in _Look.values) {
    for (final scale in [2.0, 3.0]) {
      testWidgets('fits $scale text on 320 dp, ${look.name}', (tester) async {
        final longName = List.filled(10, 'Extraordinarylongprofile').join(' ');
        final wire = _wire().cast<Map<String, Object?>>();
        wire.first['name'] = longName;
        wire.first['items'] = [
          for (var id = 0; id < 4; id++) _entry('pt-BR', id),
          ...(wire.first['items']! as List<Object?>),
        ];
        final semantics = tester.ensureSemantics();

        await _open(
          tester,
          _profiles,
          server: _server(wire),
          size: const Size(320, 640),
          textScale: scale,
          look: look,
        );

        await tester.scrollUntilVisible(
          find.text(longName),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        expectTextFits(find.text(longName));
        expectTextFits(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(RichText),
          ),
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }

    testWidgets('fits the no profile notice at 300% on 320 dp, ${look.name}', (
      tester,
    ) async {
      final server = _server()
        ..routes['GET series'] = jsonAnswer(fixture('series_no_profile'));
      final semantics = tester.ensureSemantics();

      await _open(
        tester,
        _series,
        server: server,
        size: const Size(320, 640),
        textScale: 3,
        look: look,
      );

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.text('No language profile: Bazarr does not search this title'),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }
}
