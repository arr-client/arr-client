import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';
import '../contract/manage_support.dart';

const _path = '/media/movies/voyage/voyage.mkv';

class _Radarr extends FakeRadarr {
  final routes = <String, Result<ServiceResponse, HttpError>>{};
  final held = <String, Completer<void>>{};

  final once = <String, Result<ServiceResponse, HttpError>>{};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final key = asked(request);
    final answer = await super.send(request);
    await held[key]?.future;
    return down ??
        once.remove(key) ??
        routes[key] ??
        (request.method == HttpMethod.get
            ? answer
            : failedAnswer(const NotFound(), status: 404));
  }

  List<String> get writes => [
    for (final request in requests)
      if (request.method != HttpMethod.get) asked(request),
  ];

  int count(String key) =>
      requests.where((request) => asked(request) == key).length;
}

class _Navigator extends Fake implements AppNavigator {
  final opened = <(String, Object)>[];
  late final closed = Completer<void>();

  var deleted = false;

  Future<void> _open(String flow, Object of) {
    opened.add((flow, of));
    return closed.future;
  }

  @override
  Future<void> openReleases(MediaTarget target) => _open('releases', target);

  @override
  Future<void> openEdit(ItemRef ref) => _open('edit', ref);

  final histories = <ItemRef>[];

  @override
  Future<void> openHistory(ItemRef ref) async => histories.add(ref);

  @override
  Future<bool> openDelete(ItemRef ref) async {
    await _open('delete', ref);
    return deleted;
  }
}

class _Leaving extends NavigatorObserver {
  final changes = ValueNotifier<int>(0);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      changes.value++;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      changes.value++;
}

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

Map<String, Object?> _movie({bool monitored = true}) => {
  ...fixture('movie_1')! as Map<String, Object?>,
  'title': 'The Long Voyage Home',
  'monitored': monitored,
};

Map<String, Object?> _file() => {
  ...records(fixture('moviefile')).singleWhere((file) => file['movieId'] == 1),
  'path': _path,
};

Map<String, Object?> _command(String status, {String result = 'unknown'}) => {
  ...manageObject('manage_command_search'),
  'status': status,
  'result': result,
};

CacheEntry _cached() => CacheEntry(
  instanceId: instanceId,
  kind: MediaKind.movie,
  remoteId: 1,
  sortTitle: 'old',
  state: ItemState.missing,
  monitored: true,
  qualityProfileId: 1,
  tagIds: const [],
  addedAt: DateTime.utc(2026),
  rawJson: '{"id": 1, "title": "Old", "monitored": true}',
  fetchedAt: DateTime.utc(2026),
);

_Radarr _server() => _Radarr()
  ..answers['api/v3/movie/1'] = jsonAnswer(_movie())
  ..answers['api/v3/moviefile'] = jsonAnswer([_file()])
  ..routes['PUT movie/1'] = replyJson(_movie(), status: 202)
  ..routes['POST command'] = replyJson(_command('queued'), status: 201)
  ..routes['DELETE moviefile/${_file()['id']}'] = reply('')
  ..routes['PUT moviefile/editor'] = replyJson([_file()], status: 202)
  ..answers['api/v3/qualitydefinition'] = jsonAnswer(
    fixture('qualitydefinition'),
  )
  ..answers['api/v3/language'] = jsonAnswer(fixture('language'));

void main() {
  late _Radarr server;
  late Harness harness;
  late _Navigator navigator;
  late _Leaving leaving;

  setUp(() {
    leaving = _Leaving();
    server = _server();
    navigator = _Navigator();
  });

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(400, 4000),
    double textScale = 1,
    ThemeData? theme,
    bool pushed = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final context = harness.context;
    final instance = InstanceContext(
      instance: context.instance,
      http: context.http,
      artwork: _NoArtwork(),
      navigator: navigator,
      cache: context.cache,
      logger: context.logger,
    );
    final screen = RadarrModule().routes().single;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          theme: theme ?? ArrTheme.light(),
          localizationsDelegates: const [
            RadarrLocalizations.delegate,
            ...uiLocalizationsDelegates,
          ],
          navigatorObservers: [leaving],
          builder: (context, child) => ScreenMessages(
            changes: leaving.changes,
            screen: () => leaving.changes.value,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
          initialRoute: pushed ? '/movie' : '/',
          routes: {
            '/': (context) => pushed
                ? const Scaffold()
                : screen.builder(context, instance, {'movieId': '1'}),
            '/movie': (context) =>
                screen.builder(context, instance, {'movieId': '1'}),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, {bool pushed = false}) async {
    harness = Harness(server);
    await pump(tester, pushed: pushed);
  }

  Future<void> step(
    WidgetTester tester, [
    Duration duration = const Duration(milliseconds: 500),
  ]) async {
    await tester.pump();
    await tester.pump(duration);
    await tester.pump();
  }

  Future<void> choose(WidgetTester tester, String entry) async {
    await tester.tap(find.byTooltip('More actions'));
    await step(tester);
    await tester.tap(find.text(entry));
    await step(tester);
  }

  SwitchListTile toggle(WidgetTester tester) =>
      tester.widget(find.byType(SwitchListTile));

  ButtonStyleButton button(WidgetTester tester, String label) => tester.widget(
    find.ancestor(
      of: find.text(label),
      matching: find.bySubtype<ButtonStyleButton>(),
    ),
  );

  group('monitoring', () {
    testWidgets('shows the new value at once, and success only once the '
        'server has accepted it', (tester) async {
      final answered = server.held['PUT movie/1'] = Completer<void>();
      await open(tester);

      await tester.tap(find.byType(SwitchListTile));
      await step(tester);

      expect(toggle(tester).value, isFalse);
      expect(toggle(tester).onChanged, isNull);
      expect(find.text('The movie is no longer monitored'), findsNothing);

      server.answers['api/v3/movie/1'] = jsonAnswer(_movie(monitored: false));
      answered.complete();
      await tester.pumpAndSettle();

      expect(find.text('The movie is no longer monitored'), findsOneWidget);
      expect(toggle(tester).value, isFalse);
      expect(toggle(tester).onChanged, isNotNull);
      expect(server.writes, ['PUT movie/1']);
      final sent = server.requests.singleWhere(
        (request) => request.method == HttpMethod.put,
      );
      expect(sentBody(sent), {..._movie(), 'monitored': false});
    });

    testWidgets('returns when the server rejects it, and says why', (
      tester,
    ) async {
      server.routes['PUT movie/1'] = failedAnswer(
        const Validation(['Path is in use']),
        status: 400,
      );
      await open(tester);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(toggle(tester).value, isTrue);
      expect(toggle(tester).onChanged, isNotNull);
      expect(find.textContaining('Path is in use'), findsOneWidget);
      expect(server.writes, ['PUT movie/1']);
    });

    for (final (name, failure, status, text) in [
      (
        'a 422 with several messages',
        const Validation(['Path is in use', 'Quality profile is gone']),
        422,
        'Quality profile is gone',
      ),
      ('a 403', const Forbidden(), 403, 'does not allow this account'),
      ('a 500', const ServerError(statusCode: 500), 500, '500'),
      ('a 503', const ServerError(statusCode: 503), 503, '503'),
      ('a lost connection', const Unreachable(), null, 'did not answer'),
    ]) {
      testWidgets('returns when the server answers with $name, and says '
          'why', (tester) async {
        server.routes['PUT movie/1'] = failedAnswer(failure, status: status);
        await open(tester);

        await tester.tap(find.byType(SwitchListTile));
        await tester.pumpAndSettle();

        expect(toggle(tester).value, isTrue);
        expect(toggle(tester).onChanged, isNotNull);
        expect(find.textContaining(text), findsOneWidget);
        expect(find.text('The movie is no longer monitored'), findsNothing);
        expect(server.writes, ['PUT movie/1']);
      });
    }

    testWidgets('writes onto the movie as the server has it now, not as the '
        'screen showed it', (tester) async {
      await open(tester);
      final now = {
        ..._movie(),
        'tags': [1, 2],
        'qualityProfileId': 6,
        'minimumAvailability': 'announced',
        'path': '/redacted/moved',
      };
      server.answers['api/v3/movie/1'] = jsonAnswer(now);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      final sent = server.requests.singleWhere(
        (request) => request.method == HttpMethod.put,
      );
      expect(sentBody(sent), {...now, 'monitored': false});
      expect(server.writes, ['PUT movie/1']);
    });

    testWidgets('says a movie deleted elsewhere is gone', (tester) async {
      await open(tester);
      server.answers['api/v3/movie/1'] = failedAnswer(
        const NotFound(),
        status: 404,
      );

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(
        find.text('This item no longer exists on the server.'),
        findsWidgets,
      );
      expect(server.writes, isEmpty);
      expect(find.byType(SwitchListTile), findsNothing);
    });

    testWidgets('forgets a movie deleted elsewhere when the write finds it '
        'gone', (tester) async {
      await open(tester);
      await harness.cache.put(_cached());
      expect(harness.cache.entries, hasLength(1));
      final removed = <ItemRef>[];
      harness.cache.removals.listen(removed.add);
      server.once['GET movie/1'] = failedAnswer(const NotFound(), status: 404);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(removed, [movieRef(1)]);
      expect(server.writes, isEmpty);
    });

    testWidgets('with an unknown outcome, reads the movie and does not send '
        'again', (tester) async {
      server.routes['PUT movie/1'] = failedAnswer(const OutcomeUnknown());
      await open(tester);
      final reads = server.count('GET movie/1');

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(find.textContaining('may or may not'), findsOneWidget);
      expect(server.writes, ['PUT movie/1']);
      expect(server.count('GET movie/1'), reads + 2);
      expect(toggle(tester).value, isTrue);
    });

    testWidgets('keeps an accepted value when the movie cannot be read after', (
      tester,
    ) async {
      final answered = server.held['PUT movie/1'] = Completer<void>();
      await open(tester);
      await tester.tap(find.byType(SwitchListTile));
      await step(tester);

      server.routes['GET movie/1'] = failedAnswer(const Unreachable());
      answered.complete();
      await tester.pumpAndSettle();

      expect(find.textContaining('Saved data'), findsOneWidget);
      expect(toggle(tester).value, isFalse);
      expect(toggle(tester).onChanged, isNull);

      server.routes.remove('GET movie/1');
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(toggle(tester).value, isTrue);
    });
  });

  group('server tasks', () {
    testWidgets('searches, follows the task and stops once it has ended', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.text('Search automatically'));
      await step(tester);

      expect(find.text('Search started'), findsOneWidget);
      expect(find.text('Automatic search: waiting to start'), findsOneWidget);
      expect(button(tester, 'Search automatically').onPressed, isNull);
      final sent = server.requests.singleWhere(
        (request) => request.method == HttpMethod.post,
      );
      expect(sentBody(sent), {
        'name': 'MoviesSearch',
        'movieIds': [1],
      });

      server.routes['GET command/9'] = replyJson(_command('started'));
      await step(tester, const Duration(seconds: 3));
      expect(find.text('Automatic search: running'), findsOneWidget);

      final reads = server.count('GET movie/1');
      server.routes['GET command/9'] = replyJson(
        _command('completed', result: 'successful'),
      );
      await step(tester, const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Automatic search: finished'), findsOneWidget);
      expect(button(tester, 'Search automatically').onPressed, isNotNull);
      expect(server.count('GET movie/1'), reads + 1);
      await tester.pump(const Duration(minutes: 1));
      expect(server.count('GET command/9'), 2);
      expect(server.writes, ['POST command']);
    });

    for (final (entry, body, task, message) in [
      (
        'Refresh metadata',
        {
          'name': 'RefreshMovie',
          'movieIds': [1],
        },
        'Metadata refresh',
        'Metadata refresh started',
      ),
      (
        'Rescan files',
        {'name': 'RescanMovie', 'movieId': 1},
        'File rescan',
        'File rescan started',
      ),
    ]) {
      testWidgets('$entry starts its task and shows how it ends', (
        tester,
      ) async {
        server.routes['GET command/9'] = replyJson(_command('failed'));
        await open(tester);

        await choose(tester, entry);

        expect(find.text(message), findsOneWidget);
        final sent = server.requests.singleWhere(
          (request) => request.method == HttpMethod.post,
        );
        expect(sentBody(sent), body);

        await step(tester, const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.text('$task: failed'), findsOneWidget);
      });
    }

    testWidgets('a refused task says why and can be started again', (
      tester,
    ) async {
      server.routes['POST command'] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );
      await open(tester);

      await tester.tap(find.text('Search automatically'));
      await tester.pumpAndSettle();

      expect(find.textContaining('error 500'), findsOneWidget);
      expect(find.textContaining('Automatic search:'), findsNothing);
      expect(find.text('Search started'), findsNothing);
      expect(button(tester, 'Search automatically').onPressed, isNotNull);
      expect(server.writes, ['POST command']);
    });

    testWidgets('gives up on a task it cannot read, after three tries', (
      tester,
    ) async {
      server.routes['GET command/9'] = failedAnswer(const Unreachable());
      await open(tester);
      await tester.tap(find.text('Search automatically'));
      await step(tester);

      for (var i = 0; i < 3; i++) {
        await step(tester, const Duration(seconds: 3));
      }
      await tester.pumpAndSettle();

      expect(
        find.text('Automatic search: progress could not be read'),
        findsOneWidget,
      );
      expect(find.textContaining('did not answer'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      expect(server.count('GET command/9'), 3);
      expect(button(tester, 'Search automatically').onPressed, isNotNull);
    });

    testWidgets('does not read a task while another page covers the screen', (
      tester,
    ) async {
      server.routes['GET command/9'] = replyJson(_command('started'));
      await open(tester);
      await tester.tap(find.text('Search automatically'));
      await step(tester);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));

      unawaited(
        navigator.push<void>(
          MaterialPageRoute(builder: (context) => const Scaffold()),
        ),
      );
      await step(tester);
      await tester.pump(const Duration(minutes: 1));
      expect(server.count('GET command/9'), 0);

      navigator.pop();
      await step(tester);
      await step(tester, const Duration(seconds: 3));
      expect(server.count('GET command/9'), 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('does not read a task while the app is out of sight', (
      tester,
    ) async {
      server.routes['GET command/9'] = replyJson(_command('started'));
      await open(tester);
      await tester.tap(find.text('Search automatically'));
      await step(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(minutes: 1));
      expect(server.count('GET command/9'), 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await step(tester, const Duration(seconds: 3));
      expect(server.count('GET command/9'), 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('stops following a task when the screen is left', (
      tester,
    ) async {
      server.routes['GET command/9'] = replyJson(_command('started'));
      await open(tester);
      await tester.tap(find.text('Search automatically'));
      await step(tester);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));

      expect(server.count('GET command/9'), 0);
    });
  });

  group('flows of the app', () {
    for (final (name, flow, argument) in [
      ('Interactive search', 'releases', MediaTarget(movieRef(1))),
      ('Edit movie', 'edit', movieRef(1)),
      ('Delete movie', 'delete', movieRef(1)),
    ]) {
      testWidgets('$name opens it and reads the movie when it closes', (
        tester,
      ) async {
        await open(tester);

        if (flow == 'releases') {
          await tester.tap(find.text(name));
          await step(tester);
        } else {
          await choose(tester, name);
        }

        expect(navigator.opened, [(flow, argument)]);
        final reads = server.count('GET movie/1');
        navigator.closed.complete();
        await tester.pumpAndSettle();
        expect(server.count('GET movie/1'), reads + 1);
        expect(server.writes, isEmpty);
      });
    }

    testWidgets('a movie deleted by the flow is shown as gone', (tester) async {
      await open(tester);
      await choose(tester, 'Delete movie');

      server.answers['api/v3/movie/1'] = failedAnswer(
        const NotFound(),
        status: 404,
      );
      navigator.closed.complete();
      await tester.pumpAndSettle();

      expect(
        find.text('This item no longer exists on the server.'),
        findsOneWidget,
      );
      expect(find.byTooltip('More actions'), findsNothing);
    });
  });

  testWidgets('a movie deleted by the user leaves its screen without reading '
      'it again', (tester) async {
    await open(tester, pushed: true);
    await choose(tester, 'Delete movie');
    final reads = server.count('GET movie/1');

    server.answers['api/v3/movie/1'] = failedAnswer(
      const NotFound(),
      status: 404,
    );
    navigator.deleted = true;
    navigator.closed.complete();
    await tester.pumpAndSettle();

    expect(find.byTooltip('More actions'), findsNothing);
    expect(
      find.text('This item no longer exists on the server.'),
      findsNothing,
    );
    expect(server.count('GET movie/1'), reads);
  });

  group('an answer that arrives after the screen was left', () {
    Future<void> leave(WidgetTester tester) async {
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
    }

    final actions = <(String, String, Future<void> Function(WidgetTester))>[
      (
        'the monitoring switch',
        'PUT movie/1',
        (tester) async => tester.tap(find.byType(SwitchListTile)),
      ),
      (
        'the automatic search',
        'POST command',
        (tester) async => tester.tap(find.text('Search automatically')),
      ),
      (
        'delete file',
        'DELETE moviefile/${_file()['id']}',
        (tester) async {
          await tester.tap(find.text('Delete file'));
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(FilledButton, 'Delete file'));
        },
      ),
      (
        'change file',
        'PUT moviefile/editor',
        (tester) async {
          await tester.tap(
            find.text('Change quality, language or release group'),
          );
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'NEWGRP');
          await tester.pumpAndSettle();
          await tester.tap(find.text('Review changes'));
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(FilledButton, 'Change file'));
        },
      ),
    ];

    for (final (name, key, act) in actions) {
      testWidgets('is not shown as gone, for $name', (tester) async {
        await open(tester, pushed: true);
        final answered = server.held[key] = Completer<void>();
        server.routes[key] = failedAnswer(const NotFound(), status: 404);
        await act(tester);
        await step(tester);
        await leave(tester);

        answered.complete();
        await tester.pumpAndSettle();

        expect(find.byType(SnackBar), findsNothing);
      });

      testWidgets('is shown if it is a refusal, for $name', (tester) async {
        await open(tester, pushed: true);
        final answered = server.held[key] = Completer<void>();
        server.routes[key] = failedAnswer(const Forbidden(), status: 403);
        await act(tester);
        await step(tester);
        await leave(tester);

        answered.complete();
        await tester.pumpAndSettle();

        expect(find.textContaining('does not allow'), findsOneWidget);
      });
    }
  });

  group('deleting the file', () {
    final delete = 'DELETE moviefile/${_file()['id']}';

    Future<void> ask(WidgetTester tester) async {
      await tester.tap(find.text('Delete file'));
      await tester.pumpAndSettle();
    }

    Future<void> confirm(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, 'Delete file'));
      await tester.pumpAndSettle();
    }

    testWidgets('asks first, naming the file; cancelling sends nothing', (
      tester,
    ) async {
      await open(tester);

      await ask(tester);

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(_path),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('this file of The Long Voyage Home'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(server.writes, isEmpty);
    });

    testWidgets('deletes once, and reads the files again', (tester) async {
      await open(tester);
      await ask(tester);
      server.answers['api/v3/moviefile'] = jsonAnswer(<Object>[]);
      server.answers['api/v3/movie/1'] = jsonAnswer({
        ..._movie(),
        'movieFile': null,
        'hasFile': false,
      });

      await confirm(tester);

      expect(server.writes, [delete]);
      expect(find.text('The file was deleted'), findsOneWidget);
      expect(find.text('No file'), findsOneWidget);
    });

    testWidgets('with an unknown outcome, says so, looks and does not send '
        'again', (tester) async {
      server.routes[delete] = failedAnswer(const OutcomeUnknown());
      await open(tester);
      final reads = server.count('GET moviefile');
      await ask(tester);

      await confirm(tester);

      expect(find.textContaining('may or may not'), findsOneWidget);
      expect(find.text('The file was deleted'), findsNothing);
      expect(server.writes, [delete]);
      expect(server.count('GET moviefile'), reads + 1);
    });

    testWidgets('a refusal says why and leaves the file', (tester) async {
      server.routes[delete] = failedAnswer(const Forbidden(), status: 403);
      await open(tester);
      await ask(tester);

      await confirm(tester);

      expect(find.textContaining('does not allow'), findsOneWidget);
      expect(find.text(_path), findsOneWidget);
      expect(button(tester, 'Delete file').onPressed, isNotNull);
      expect(server.writes, [delete]);
    });

    testWidgets('deletes nothing when the file changed meanwhile', (
      tester,
    ) async {
      await open(tester);
      await ask(tester);
      server.answers['api/v3/moviefile'] = jsonAnswer([
        {..._file(), 'id': 99, 'path': '/media/movies/voyage/better.mkv'},
      ]);
      final refresh = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator, skipOffstage: false),
      );
      await refresh.onRefresh();
      await tester.pumpAndSettle();

      await confirm(tester);

      expect(server.writes, isEmpty);
      expect(find.textContaining('Nothing was deleted'), findsOneWidget);
    });

    testWidgets('is not offered for a file that was not listed', (
      tester,
    ) async {
      server.answers['api/v3/moviefile'] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );

      await open(tester);

      expect(button(tester, 'Delete file').onPressed, isNull);
    });
  });

  group('the file card', () {
    final change = 'Change quality, language or release group';

    Map<String, Object?> rich() => {
      ..._file(),
      'releaseGroup': 'GROUPX',
      'sceneName': 'The.Long.Voyage.Home.2008.1080p.BluRay-GROUPX',
      'customFormats': [
        {'id': 1, 'name': 'Remux Tier'},
        {'id': 2, 'name': 'HDR10'},
      ],
      'customFormatScore': 175,
      'qualityCutoffNotMet': true,
      'relativePath': 'voyage.mkv',
    };

    testWidgets('shows the details of the file and its cutoff in words', (
      tester,
    ) async {
      server.answers['api/v3/moviefile'] = jsonAnswer([rich()]);

      await open(tester);

      for (final text in [
        'Release group',
        'GROUPX',
        'Scene name',
        'The.Long.Voyage.Home.2008.1080p.BluRay-GROUPX',
        'Custom formats',
        'Remux Tier, HDR10',
        'Custom format score',
        '175',
        'Added',
        'File name',
        'voyage.mkv',
        'Below cutoff, an upgrade is wanted',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.byIcon(Icons.warning_amber), findsOneWidget);
    });

    testWidgets('says the cutoff is met, with its own icon', (tester) async {
      await open(tester);

      expect(find.text('Cutoff met'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsWidgets);
    });

    testWidgets('leads to the history of the movie', (tester) async {
      await open(tester);

      await tester.tap(find.text('File history'));

      expect(navigator.histories, [movieRef(1)]);
      expect(server.writes, isEmpty);
    });

    Future<void> fillAndReview(
      WidgetTester tester, {
      String group = 'NEWGRP',
    }) async {
      await tester.tap(find.text(change));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), group);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review changes'));
      await tester.pumpAndSettle();
    }

    Future<void> confirm(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, 'Change file'));
      await tester.pumpAndSettle();
    }

    final put = 'PUT moviefile/editor';

    testWidgets('asks first, naming the file and what is set; cancelling '
        'sends nothing', (tester) async {
      await open(tester);

      await fillAndReview(tester);

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(_path),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('sets the release group to NEWGRP'),
        findsOneWidget,
      );
      expect(
        find.textContaining('not touched, moved or renamed'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(server.writes, isEmpty);
    });

    testWidgets('offers nothing to send until something is changed', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text(change));
      await tester.pumpAndSettle();

      expect(button(tester, 'Review changes').onPressed, isNull);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(find.text('Choose at least one language'), findsOneWidget);
      expect(button(tester, 'Review changes').onPressed, isNull);

      await tester.tap(find.text('German'));
      await tester.pumpAndSettle();

      expect(find.text('Choose at least one language'), findsNothing);
      expect(button(tester, 'Review changes').onPressed, isNotNull);
    });

    testWidgets('changes the file once and reads the files again', (
      tester,
    ) async {
      await open(tester);
      final reads = server.count('GET moviefile');
      server.answers['api/v3/moviefile'] = jsonAnswer([
        {..._file(), 'releaseGroup': 'NEWGRP'},
      ]);

      await fillAndReview(tester);
      await confirm(tester);

      expect(server.writes, [put]);
      final sent = server.requests.singleWhere(
        (request) => request.method == HttpMethod.put,
      );
      expect(sentBody(sent), {
        'movieFileIds': [_file()['id']],
        'releaseGroup': 'NEWGRP',
      });
      expect(find.text('The file was changed'), findsOneWidget);
      expect(find.text('NEWGRP'), findsOneWidget);
      expect(server.count('GET moviefile'), reads + 1);
    });

    testWidgets('keeps every control of the file off while the change is '
        'on its way, and sends it once', (tester) async {
      await open(tester);
      final answered = server.held[put] = Completer<void>();

      await fillAndReview(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Change file'));
      await step(tester);

      expect(button(tester, change).onPressed, isNull);
      expect(button(tester, 'Delete file').onPressed, isNull);
      expect(find.text('The file was changed'), findsNothing);
      expect(server.writes, [put]);

      answered.complete();
      await tester.pumpAndSettle();

      expect(find.text('The file was changed'), findsOneWidget);
      expect(button(tester, change).onPressed, isNotNull);
      expect(server.writes, [put]);
    });

    testWidgets('with an unknown outcome, says so, looks and does not send '
        'again', (tester) async {
      server.routes[put] = failedAnswer(const OutcomeUnknown());
      await open(tester);
      final reads = server.count('GET moviefile');

      await fillAndReview(tester);
      await confirm(tester);

      expect(find.textContaining('may or may not'), findsOneWidget);
      expect(find.text('The file was changed'), findsNothing);
      expect(server.writes, [put]);
      expect(server.count('GET moviefile'), reads + 1);
      expect(button(tester, change).onPressed, isNotNull);
    });

    for (final (name, failure, status, text) in [
      ('a refusal', const Forbidden(), 403, 'does not allow'),
      (
        'a validation message',
        const Validation(['Languages are invalid']),
        400,
        'Languages are invalid',
      ),
      ('a server error', const ServerError(statusCode: 500), 500, '500'),
      ('a lost connection', const Unreachable(), null, 'did not answer'),
    ]) {
      testWidgets('$name says why, leaves the file and sends once', (
        tester,
      ) async {
        server.routes[put] = failedAnswer(failure, status: status);
        await open(tester);

        await fillAndReview(tester);
        await confirm(tester);

        expect(find.textContaining(text), findsOneWidget);
        expect(find.text('The file was changed'), findsNothing);
        expect(button(tester, change).onPressed, isNotNull);
        expect(server.writes, [put]);
      });
    }

    testWidgets('changes nothing when the file changed meanwhile', (
      tester,
    ) async {
      await open(tester);
      await fillAndReview(tester);
      server.answers['api/v3/moviefile'] = jsonAnswer([
        {..._file(), 'id': 99, 'path': '/media/movies/voyage/better.mkv'},
      ]);
      final refresh = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator, skipOffstage: false),
      );
      await refresh.onRefresh();
      await tester.pumpAndSettle();

      await confirm(tester);

      expect(server.writes, isEmpty);
      expect(find.textContaining('Nothing was changed'), findsOneWidget);
    });

    testWidgets('says why when the qualities cannot be read, and offers '
        'a retry', (tester) async {
      server.answers['api/v3/qualitydefinition'] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );
      await open(tester);

      await tester.tap(find.text(change));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('qualities and languages could not be loaded'),
        findsOneWidget,
      );
      expect(find.text('Review changes'), findsNothing);
      server.answers['api/v3/qualitydefinition'] = jsonAnswer(
        fixture('qualitydefinition'),
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Review changes'), findsOneWidget);
      expect(server.writes, isEmpty);
    });

    testWidgets('is not offered for a file that was not listed', (
      tester,
    ) async {
      server.answers['api/v3/moviefile'] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );

      await open(tester);

      expect(button(tester, change).onPressed, isNull);
    });
  });

  testWidgets('with saved data only, nothing can be changed', (tester) async {
    harness = Harness(server);
    await succeed(harness.library.item(movieRef(1)));
    server.down = failedAnswer(const Unreachable());

    await pump(tester);

    expect(toggle(tester).onChanged, isNull);
    for (final label in [
      'Search automatically',
      'Interactive search',
      'Delete file',
      'Change quality, language or release group',
    ]) {
      expect(button(tester, label).onPressed, isNull, reason: label);
    }
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    expect(find.text('Edit movie'), findsNothing);
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
  ]) {
    testWidgets('the actions fit a small phone at 200% text, $name', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      server.routes['GET command/9'] = replyJson(
        _command('completed', result: 'successful'),
      );
      harness = Harness(server);
      await pump(
        tester,
        size: const Size(320, 640),
        textScale: 2,
        theme: theme,
      );
      Future<void> meetsGuidelines() async {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expect(tester.takeException(), isNull);
      }

      Future<void> show(String text) async {
        await tester.scrollUntilVisible(
          find.text(text),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text(text));
        await step(tester);
      }

      await show('Search automatically');
      await tester.tap(find.text('Search automatically'));
      await step(tester);
      await step(tester, const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await show('Automatic search: finished');
      await meetsGuidelines();

      await show('Delete file');
      await meetsGuidelines();
      ScaffoldMessenger.of(tester.element(find.byType(ListView)))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete file'));
      await tester.pumpAndSettle();
      await meetsGuidelines();
      semantics.dispose();
    });
  }
}
