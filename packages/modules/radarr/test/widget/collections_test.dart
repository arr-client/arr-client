import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:radarr/src/movie_route.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';
import '../contract/manage_support.dart';

List<Map<String, Object?>> _recorded() =>
    (jsonDecode(
              File('test/fixtures/versions/7.0.3.10918/collection.json')
                  .readAsStringSync(),
            )!
            as List<Object?>)
        .cast<Map<String, Object?>>();

Map<String, Object?> _command(String status, [String? result]) => {
  ...manageObject('manage_command_search'),
  'id': 9,
  'name': 'RefreshCollections',
  'status': status,
  'result': result ?? 'unknown',
};

List<Map<String, Object?>> _library() =>
    (jsonDecode(
              File('test/fixtures/versions/7.0.3.10918/movie.json')
                  .readAsStringSync(),
            )!
            as List<Object?>)
        .cast<Map<String, Object?>>();

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

class _Radarr extends FakeRadarr {
  _Radarr() {
    collections = _recorded();
  }

  late List<Map<String, Object?>> collections;

  Result<ServiceResponse, HttpError>? monitorAnswer;

  Result<ServiceResponse, HttpError>? commandAnswer;

  Completer<void>? holdMonitor;

  Completer<void>? holdCommand;

  Completer<void>? holdLibrary;

  var commandStatus = 'completed';

  var commandResult = 'successful';

  var addOnCommand = true;

  var applyMonitorOnFailure = false;

  List<String> get writes => [
    for (final request in requests)
      if (request.method != HttpMethod.get) asked(request),
  ];

  int get reads =>
      requests.where((request) => asked(request) == 'GET collection').length;

  Map<String, Object?> get first => collections.first;

  void _addMissing() {
    for (final collection in collections) {
      for (final movie in (collection['movies']! as List<Object?>)) {
        (movie! as Map<String, Object?>)['isExisting'] = true;
      }
      collection['missingMovies'] = 0;
    }
  }

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final key = asked(request);
    if (key == 'GET collection') {
      requests.add(request);
      return down ?? jsonAnswer(collections);
    }
    if (key == 'PUT collection') {
      requests.add(request);
      await holdMonitor?.future;
      final body = sentBody(request)! as Map<String, Object?>;
      if (monitorAnswer == null || applyMonitorOnFailure) {
        for (final collection in collections) {
          if ((body['collectionIds']! as List<Object?>).contains(
            collection['id'],
          )) {
            collection['monitored'] = body['monitored'];
          }
        }
      }
      return monitorAnswer ?? jsonAnswer(collections);
    }
    if (key == 'GET movie' && down == null) {
      requests.add(request);
      await holdLibrary?.future;
      return jsonAnswer(movies);
    }
    if (key == 'POST command') {
      requests.add(request);
      await holdCommand?.future;
      if (addOnCommand) _addMissing();
      return commandAnswer ?? replyJson(_command('queued'), status: 201);
    }
    if (key == 'GET command/9') {
      requests.add(request);
      return jsonAnswer(_command(commandStatus, commandResult));
    }
    return super.send(request);
  }
}

void main() {
  late _Radarr server;

  setUp(() {
    server = _Radarr();
  });

  Future<void> open(
    WidgetTester tester, {
    double width = 400,
    double textScale = 1,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = Size(width, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final harness = Harness(server);
    final context = harness.context;
    final instance = InstanceContext(
      instance: context.instance,
      http: context.http,
      artwork: _NoArtwork(),
      navigator: context.navigator,
      cache: context.cache,
      logger: context.logger,
    );
    final screen = RadarrModule().routes().singleWhere(
      (screen) => screen.path == collectionsPath,
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) =>
              screen.builder(context, instance, const {}),
        ),
        GoRoute(
          path: '/instances/:instanceId/$movieDetailPattern',
          builder: (context, state) => Scaffold(
            body: Text('movie page ${state.pathParameters['movieId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp.router(
          routerConfig: router,
          theme: theme ?? ArrTheme.light(),
          darkTheme: theme ?? ArrTheme.dark(),
          themeMode: switch (theme?.brightness) {
            null => ThemeMode.system,
            Brightness.dark => ThemeMode.dark,
            Brightness.light => ThemeMode.light,
          },
          localizationsDelegates: const [
            RadarrLocalizations.delegate,
            ...uiLocalizationsDelegates,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> monitor(WidgetTester tester) async {
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Add movies'),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(CommandFollower.pollEvery);
    await tester.pumpAndSettle();
  }

  test('the module registers the collections screen beside the movie', () {
    expect(RadarrModule().routes().map((screen) => screen.path), [
      movieDetailPattern,
      collectionsPath,
    ]);
  });

  group('reading', () {
    testWidgets('a collection says how many movies the library has, what '
        'is missing and whether it is monitored', (tester) async {
      await open(tester);

      expect(find.text('Collections'), findsOneWidget);
      expect(find.text('2 of 5 movies in the library'), findsOneWidget);
      expect(find.text('3 missing'), findsOneWidget);
      expect(find.text('Not monitored'), findsOneWidget);
      expect(
        find.text('Monitor the collection to add its missing movies.'),
        findsOneWidget,
      );
      expect(find.textContaining('Add 3 missing movies'), findsNothing);
      expect(server.writes, isEmpty);
    });

    testWidgets('the movies are listed with the state of each', (tester) async {
      await open(tester);

      await tester.tap(find.text('Movies (5)'));
      await tester.pumpAndSettle();

      expect(find.text('In the library'), findsNWidgets(2));
      expect(find.text('Not in the library'), findsNWidgets(3));
      expect(find.textContaining('1995'), findsOneWidget);
      expect(find.textContaining('81 min'), findsOneWidget);
    });

    testWidgets('a movie on the exclusion list is not counted missing', (
      tester,
    ) async {
      for (final movie in server.first['movies']! as List<Object?>) {
        final record = movie! as Map<String, Object?>;
        if (record['isExisting'] == false) record['isExcluded'] = true;
      }

      await open(tester);
      await tester.tap(find.text('Movies (5)'));
      await tester.pumpAndSettle();

      expect(find.text('3 missing'), findsNothing);
      expect(find.text('Every movie is in the library'), findsOneWidget);
      expect(find.text('On the exclusion list'), findsNWidgets(3));
    });

    testWidgets('no collection says when one appears', (tester) async {
      server.collections = [];

      await open(tester);

      expect(find.textContaining('Radarr has no collections'), findsOneWidget);
    });

    testWidgets('a failed read says why and offers a retry', (tester) async {
      server.down = failedAnswer(const Unreachable());

      await open(tester);

      expect(find.text('Retry'), findsOneWidget);
      server.down = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Collections'), findsOneWidget);
      expect(find.text('2 of 5 movies in the library'), findsOneWidget);
    });
  });

  group('opening a movie of a collection', () {
    setUp(() => server.movies = _library());

    Future<void> expand(WidgetTester tester) async {
      await tester.tap(find.text('Movies (5)'));
      await tester.pumpAndSettle();
    }

    testWidgets('a movie in the library opens its page, found by its TMDB id '
        'in one read of the library', (tester) async {
      await open(tester);
      await expand(tester);
      final before = server.requests.length;

      await tester.tap(find.text('redacted-7'));
      await tester.pumpAndSettle();

      expect(find.text('movie page 8'), findsOneWidget);
      final sent = server.requests.skip(before).toList();
      expect(sent.map(asked), ['GET movie']);
      expect(sent.single.query, isEmpty);
      expect(server.writes, isEmpty);
    });

    testWidgets('a movie in the library is spoken as a button with a hint', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      await expand(tester);

      final node = tester.getSemantics(find.text('redacted-7'));

      expect(node.hint, 'Opens the movie page');
      expect(node.flagsCollection.isButton, isTrue);
      semantics.dispose();
    });

    testWidgets('a movie that is not in the library has no way to open', (
      tester,
    ) async {
      await open(tester);
      await expand(tester);
      final before = server.requests.length;

      await tester.tap(find.text('Not in the library').first);
      await tester.pumpAndSettle();

      expect(find.textContaining('movie page'), findsNothing);
      expect(server.requests.length, before);
      expect(find.byIcon(Icons.chevron_right), findsNWidgets(2));
    });

    testWidgets('a movie the library no longer has says so and stays', (
      tester,
    ) async {
      server.movies = [];
      await open(tester);
      await expand(tester);

      await tester.tap(find.text('redacted-7'));
      await tester.pumpAndSettle();

      expect(
        find.text('This movie is not in the library any more.'),
        findsOneWidget,
      );
      expect(find.textContaining('movie page'), findsNothing);
    });

    testWidgets('a failed read says why and stays', (tester) async {
      await open(tester);
      await expand(tester);
      server.down = failedAnswer(const Unreachable());

      await tester.tap(find.text('redacted-7'));
      await tester.pumpAndSettle();

      expect(find.textContaining('movie page'), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('a second tap while the library is read sends one read', (
      tester,
    ) async {
      server.holdLibrary = Completer<void>();
      await open(tester);
      await expand(tester);
      final before = server.requests.length;

      final row = find.text('redacted-7');
      await tester.tap(row);
      await tester.pump();
      await tester.tap(row, warnIfMissed: false);
      await tester.pump();
      server.holdLibrary!.complete();
      await tester.pumpAndSettle();

      expect(
        server.requests.skip(before).where((r) => asked(r) == 'GET movie'),
        hasLength(1),
      );
      expect(find.text('movie page 8'), findsOneWidget);
    });
  });

  group('monitoring', () {
    testWidgets('turning it on sends one write, then reads again', (
      tester,
    ) async {
      await open(tester);

      await monitor(tester);

      expect(server.writes, ['PUT collection']);
      final write = server.requests.singleWhere(
        (request) => request.method == HttpMethod.put,
      );
      expect(sentBody(write), {
        'collectionIds': [1],
        'monitored': true,
      });
      expect(server.reads, 2);
      expect(find.text('The collection is monitored.'), findsOneWidget);
      expect(find.text('Add 3 missing movies'), findsOneWidget);
    });

    testWidgets('a second tap while it saves sends nothing more', (
      tester,
    ) async {
      server.holdMonitor = Completer<void>();
      await open(tester);

      await tester.tap(find.byType(Switch));
      await tester.pump();
      await tester.tap(find.byType(Switch), warnIfMissed: false);
      await tester.pump();

      expect(server.writes, ['PUT collection']);
      server.holdMonitor!.complete();
      await tester.pumpAndSettle();
      expect(server.writes, ['PUT collection']);
    });

    testWidgets('a refusal leaves it off and says why', (tester) async {
      server.monitorAnswer = failedAnswer(const Forbidden(), status: 403);
      await open(tester);

      await monitor(tester);

      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(find.text('Not monitored'), findsOneWidget);
    });

    testWidgets('an unknown outcome reads the collections again and shows '
        'what the server holds', (tester) async {
      server
        ..monitorAnswer = failedAnswer(const OutcomeUnknown())
        ..applyMonitorOnFailure = true;
      await open(tester);

      await monitor(tester);

      expect(server.reads, greaterThanOrEqualTo(2));
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(find.text('Monitored'), findsWidgets);
    });
  });

  group('adding the missing movies', () {
    setUp(() {
      server.first['monitored'] = true;
    });

    testWidgets('names the count and the collection and sends nothing '
        'until confirmed', (tester) async {
      await open(tester);

      await tester.tap(find.text('Add 3 missing movies'));
      await tester.pumpAndSettle();

      expect(find.text('Add 3 movies to the library?'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('redacted-1'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('does not search'), findsOneWidget);
      expect(server.writes, isEmpty);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(server.writes, isEmpty);
    });

    testWidgets('says that it searches when the collection searches on add', (
      tester,
    ) async {
      server.first['searchOnAdd'] = true;
      await open(tester);

      await tester.tap(find.text('Add 3 missing movies'));
      await tester.pumpAndSettle();

      expect(find.textContaining('searches for them'), findsOneWidget);
    });

    testWidgets('sends RefreshCollections once for that collection and '
        'reports what was added', (tester) async {
      await open(tester);

      await tester.tap(find.text('Add 3 missing movies'));
      await tester.pumpAndSettle();
      await confirm(tester);
      await settle(tester);

      expect(server.writes, ['POST command']);
      final write = server.requests.singleWhere(
        (request) => request.method == HttpMethod.post,
      );
      expect(sentBody(write), {
        'name': 'RefreshCollections',
        'collectionIds': [1],
      });
      expect(find.text('Added 3 movies.'), findsOneWidget);
      expect(find.text('Every movie is in the library'), findsOneWidget);
      expect(find.textContaining('Add 3 missing'), findsNothing);
    });

    testWidgets('reports from the reread when the command says it failed '
        'but the movies are there', (tester) async {
      server
        ..commandStatus = 'failed'
        ..commandResult = 'unsuccessful';
      await open(tester);

      await tester.tap(find.text('Add 3 missing movies'));
      await tester.pumpAndSettle();
      await confirm(tester);
      await settle(tester);

      expect(find.text('Added 3 movies.'), findsOneWidget);
    });

    testWidgets('says so when none was added', (tester) async {
      server.addOnCommand = false;
      await open(tester);

      await tester.tap(find.text('Add 3 missing movies'));
      await tester.pumpAndSettle();
      await confirm(tester);
      await settle(tester);

      expect(
        find.text('No movie is in the library yet. Check again in a moment.'),
        findsOneWidget,
      );
      expect(find.text('3 missing'), findsOneWidget);
    });

    testWidgets('says how many of them were added when only some were', (
      tester,
    ) async {
      server.addOnCommand = false;
      await open(tester);
      await tester.tap(find.text('Add 3 missing movies'));
      await tester.pumpAndSettle();
      final movies = server.first['movies']! as List<Object?>;
      (movies[2]! as Map<String, Object?>)['isExisting'] = true;
      await confirm(tester);
      await settle(tester);

      expect(
        find.text(
          'Added 1 of 3 movies. The server may still be adding the rest.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a refusal says why and reads nothing as added', (
      tester,
    ) async {
      server.commandAnswer = failedAnswer(const ServerError(), status: 500);
      await open(tester);

      await tester.tap(find.text('Add 3 missing movies'));
      await tester.pumpAndSettle();
      await confirm(tester);
      await tester.pumpAndSettle();

      expect(server.writes, ['POST command']);
      expect(find.textContaining('Added'), findsNothing);
      expect(find.text('Add 3 missing movies'), findsOneWidget);
    });

    testWidgets('an unknown outcome reads the collections again and does '
        'not send again', (tester) async {
      server.commandAnswer = failedAnswer(const OutcomeUnknown());
      await open(tester);
      final before = server.reads;

      await tester.tap(find.text('Add 3 missing movies'));
      await tester.pumpAndSettle();
      await confirm(tester);
      await tester.pumpAndSettle();

      expect(server.writes, ['POST command']);
      expect(server.reads, greaterThan(before));
    });

    testWidgets('a second tap while the command is in flight sends nothing', (
      tester,
    ) async {
      server.holdCommand = Completer<void>();
      await open(tester);

      await tester.tap(find.text('Add 3 missing movies'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Add movies'),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      final button = find.widgetWithText(FilledButton, 'Add 3 missing movies');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      expect(server.writes, ['POST command']);

      server.holdCommand!.complete();
      await settle(tester);
      expect(server.writes.where((w) => w == 'POST command'), hasLength(1));
    });
  });

  group('accessibility', () {
    for (final (name, width, scale) in const [
      ('320 dp at 200% text', 320.0, 2.0),
      ('412 dp', 412.0, 1.0),
    ]) {
      testWidgets('is reachable by every control at $name', (tester) async {
        final semantics = tester.ensureSemantics();
        server.first['monitored'] = true;
        await open(tester, width: width, textScale: scale);
        await tester.tap(find.textContaining('Movies ('));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
      });
    }

    for (final (theme, name) in [
      (ArrTheme.light(), 'light'),
      (ArrTheme.dark(), 'dark'),
      (ArrTheme.dark(trueBlack: true), 'true black'),
    ]) {
      for (final scale in const [2.0, 3.0]) {
        testWidgets('a movie of the library is a reachable button at 320 dp, '
            '${(scale * 100).round()}% text, $name theme', (tester) async {
          final semantics = tester.ensureSemantics();
          server.movies = _library();
          await open(tester, width: 320, textScale: scale, theme: theme);
          await tester.ensureVisible(find.textContaining('Movies ('));
          await tester.pumpAndSettle();
          await tester.tap(find.textContaining('Movies ('));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          await tester.scrollUntilVisible(
            find.text('redacted-7'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.byIcon(Icons.chevron_right), findsWidgets);
          await expectAccessibleThroughout(tester, bothThemes: false);
          semantics.dispose();
        });
      }
    }

    testWidgets('a collection is one spoken block with its facts', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await open(tester);

      expect(
        find.bySemanticsLabel(
          RegExp(
            'redacted-1.*2 of 5 movies in the library.*3 missing.*Not monitored',
            dotAll: true,
          ),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });
}
