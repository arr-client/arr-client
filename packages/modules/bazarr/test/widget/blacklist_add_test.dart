import 'dart:async';

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

class _Server extends FakeBazarr {
  final held = <String, Completer<void>>{};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = await super.send(request);
    await held[asked(request)]?.future;
    return answer;
  }
}

const _main = '/instances/$instanceId/bazarr/subtitles';
const _movie2 = '$_main/movies/2';
const _post = 'POST movies/blacklist';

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

Future<Harness> _history(
  WidgetTester tester, {
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
}) async {
  final harness = await _open(
    tester,
    _main,
    server: server,
    size: size,
    textScale: textScale,
    look: look,
  );
  await _tap(tester, find.text('History'));
  return harness;
}

final _blacklistButton = find.widgetWithText(
  TextButton,
  'Blacklist and delete',
);

List<ServiceRequest> _writes(Harness harness) => [
  for (final request in harness.server.requests)
    if (request.method != HttpMethod.get) request,
];

Map<String, Object?> _event({
  required int action,
  required String? subsId,
  String path = '/redacted/66.srt',
  String? provider = 'redacted-88',
  bool blacklisted = false,
  int radarrId = 2,
}) => {
  ...records('movies_history').first,
  'radarrId': radarrId,
  'action': action,
  'subs_id': subsId,
  'subtitles_path': path,
  'provider': provider,
  'blacklisted': blacklisted,
};

FakeBazarr _serving(List<Map<String, Object?>> data, [FakeBazarr? base]) {
  final server = base ?? FakeBazarr();
  server.routes['GET movies/history'] = jsonAnswer({
    'data': data,
    'total': data.length,
  });
  return server;
}

Future<Harness> _openDialog(WidgetTester tester, {FakeBazarr? server}) async {
  final harness = await _history(
    tester,
    server: _serving([_event(action: 2, subsId: 'one')], server),
  );
  await _tap(tester, _blacklistButton);
  return harness;
}

Finder get _confirm => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.bySubtype<FilledButton>(),
);

void main() {
  group('the buttons', () {
    testWidgets('are on the downloads that are still the file on disk', (
      tester,
    ) async {
      await _history(tester);

      expect(_blacklistButton, findsNWidgets(3));
    });

    testWidgets('are not on a newer download of the same file', (tester) async {
      await _history(
        tester,
        server: _serving([
          _event(action: 1, subsId: 'new'),
          _event(action: 2, subsId: 'old'),
        ]),
      );

      expect(_blacklistButton, findsOneWidget);
    });

    testWidgets('stay on a download followed by a synchronization', (
      tester,
    ) async {
      await _history(
        tester,
        server: _serving([
          _event(action: 5, subsId: null),
          _event(action: 1, subsId: 'one'),
        ]),
      );

      expect(_blacklistButton, findsOneWidget);
    });

    testWidgets('are not on a download followed by a deletion', (tester) async {
      await _history(
        tester,
        server: _serving([
          _event(action: 0, subsId: null),
          _event(action: 1, subsId: 'one'),
        ]),
      );

      expect(_blacklistButton, findsNothing);
    });

    for (final (label, record) in <(String, Map<String, Object?>)>[
      (
        'a blacklisted event',
        _event(action: 1, subsId: 'a', blacklisted: true),
      ),
      (
        'an event with no provider',
        _event(action: 1, subsId: 'a', provider: null),
      ),
      ('an event with no id', _event(action: 1, subsId: null)),
      ('a deletion', _event(action: 0, subsId: 'a')),
      ('a synchronization', _event(action: 5, subsId: 'a')),
      ('an upload', _event(action: 4, subsId: 'a')),
      ('a translation', _event(action: 6, subsId: 'a')),
      ('an unknown action', _event(action: 99, subsId: 'a')),
      (
        'an event with no path',
        {..._event(action: 1, subsId: 'a'), 'subtitles_path': null},
      ),
    ]) {
      testWidgets('are not on $label', (tester) async {
        await _history(tester, server: _serving([record]));

        expect(_blacklistButton, findsNothing);
      });
    }

    testWidgets('are spoken with the language and the title', (tester) async {
      final semantics = tester.ensureSemantics();
      await _history(
        tester,
        server: _serving([_event(action: 2, subsId: 'one')]),
      );

      expect(
        find.bySemanticsLabel(
          RegExp('Blacklist and delete the en subtitle of'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('the confirmation', () {
    testWidgets('names the title, language and provider and the loss', (
      tester,
    ) async {
      await _openDialog(tester);

      final dialog = find.byType(AlertDialog);
      String inDialog(Pattern text) => find
          .descendant(of: dialog, matching: find.textContaining(text))
          .evaluate()
          .map((element) => (element.widget as Text).data)
          .join();
      final title = records('movies_history').first['title']! as String;
      expect(find.text('Blacklist and delete this subtitle?'), findsOneWidget);
      expect(inDialog('$title, en, from redacted-88'), isNotEmpty);
      expect(inDialog('deleted from the disk of Home'), isNotEmpty);
      expect(inDialog('This cannot be undone.'), isNotEmpty);
      expect(inDialog('will never use this subtitle again'), isNotEmpty);
      expect(inDialog('searches for a replacement'), isNotEmpty);
      expect(inDialog('sent once and not repeated'), isNotEmpty);
    });

    testWidgets('never shows the path of the file', (tester) async {
      await _openDialog(tester);

      expect(find.textContaining('/redacted'), findsNothing);
      expect(find.textContaining('.srt'), findsNothing);
    });

    testWidgets('sends nothing when cancelled', (tester) async {
      final harness = await _openDialog(tester);

      await _tap(tester, find.text('Cancel'));

      expect(_writes(harness), isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('reads the title and its history before it asks', (
      tester,
    ) async {
      final harness = await _history(
        tester,
        server: _serving([_event(action: 2, subsId: 'one')]),
      );
      harness.server.requests.clear();

      await _tap(tester, _blacklistButton);

      expect(harness.server.sent, ['GET movies', 'GET movies/history']);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('sends nothing when the file is not listed any more', (
      tester,
    ) async {
      final server = _serving([_event(action: 2, subsId: 'one')]);
      server.routes['GET movies'] = jsonAnswer({
        'data': [
          {
            ...records('movies').firstWhere((r) => r['radarrId'] == 2),
            'subtitles': <Object?>[],
          },
        ],
        'total': 1,
      });
      final harness = await _history(tester, server: server);

      await _tap(tester, _blacklistButton);

      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.textContaining('no longer shows this subtitle as the file'),
        findsOneWidget,
      );
      expect(_writes(harness), isEmpty);
    });

    testWidgets('sends nothing when the title history shows another download', (
      tester,
    ) async {
      final harness = await _history(
        tester,
        server: _serving([_event(action: 2, subsId: 'one')]),
      );
      harness.server.routes['GET movies/history'] = jsonAnswer({
        'data': [
          _event(action: 1, subsId: 'two'),
          _event(action: 2, subsId: 'one'),
        ],
        'total': 2,
      });

      await _tap(tester, _blacklistButton);

      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.textContaining('no longer shows this subtitle as the file'),
        findsOneWidget,
      );
      expect(_writes(harness), isEmpty);
    });

    testWidgets('sends nothing when the check cannot be read', (tester) async {
      final server = _serving([_event(action: 2, subsId: 'one')]);
      final harness = await _history(tester, server: server);
      server.routes['GET movies'] = failedAnswer(const Unreachable());

      await _tap(tester, _blacklistButton);

      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text(
          'Nothing was sent, as the subtitle could not be checked first. Try again.',
        ),
        findsOneWidget,
      );
      expect(_writes(harness), isEmpty);
    });

    testWidgets('sends nothing when the file went while it was open', (
      tester,
    ) async {
      final harness = await _openDialog(tester);
      harness.server.routes['GET movies'] = jsonAnswer({
        'data': [
          {
            ...records('movies').firstWhere((r) => r['radarrId'] == 2),
            'subtitles': <Object?>[],
          },
        ],
        'total': 1,
      });

      await _tap(tester, _confirm);

      expect(_writes(harness), isEmpty);
      expect(
        find.textContaining('no longer shows this subtitle as the file'),
        findsOneWidget,
      );
    });

    testWidgets('sends nothing when the history changed while it was open', (
      tester,
    ) async {
      final harness = await _openDialog(tester);
      harness.server.routes['GET movies/history'] = jsonAnswer({
        'data': [
          _event(action: 0, subsId: null),
          _event(action: 2, subsId: 'one'),
        ],
        'total': 2,
      });

      await _tap(tester, _confirm);

      expect(_writes(harness), isEmpty);
    });

    testWidgets('sends nothing when the check cannot be read after it', (
      tester,
    ) async {
      final harness = await _openDialog(tester);
      harness.server.routes['GET movies/history'] = failedAnswer(
        const Unreachable(),
      );

      await _tap(tester, _confirm);

      expect(_writes(harness), isEmpty);
      expect(find.textContaining('could not be checked first'), findsOneWidget);
    });
  });

  group('a confirmed blacklisting', () {
    testWidgets('sends one write with the five values and says so', (
      tester,
    ) async {
      final server = _Server();
      server.routes[_post] = noContent();
      final harness = await _openDialog(tester, server: server);

      await _tap(tester, _confirm);

      final writes = _writes(harness);
      expect(writes, hasLength(1));
      expect(asked(writes.single), _post);
      expect(queryOf(writes.single), {'radarrid': '2'});
      expect(formOf(writes.single), {
        'provider': 'redacted-88',
        'subs_id': 'one',
        'language': 'en',
        'subtitles_path': '/redacted/66.srt',
      });
      expect(
        find.text(
          'The subtitle was deleted and blacklisted on Home. It searches for a replacement.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('/redacted'), findsNothing);
    });

    testWidgets('reads the history again afterwards', (tester) async {
      final server = _Server();
      server.routes[_post] = noContent();
      final harness = await _openDialog(tester, server: server);
      harness.server.requests.clear();

      await _tap(tester, _confirm);

      expect(harness.server.sent, [
        'GET movies',
        'GET movies/history',
        _post,
        'GET movies/history',
      ]);
    });

    testWidgets('takes the recorded answer as accepted', (tester) async {
      final server = _Server();
      server.routes[_post] = textAnswer(recorded('blacklist_added'));
      await _openDialog(tester, server: server);

      await _tap(tester, _confirm);

      expect(
        find.textContaining('was deleted and blacklisted'),
        findsOneWidget,
      );
    });

    testWidgets('is never sent twice while the first is under way', (
      tester,
    ) async {
      final server = _Server();
      server.routes[_post] = noContent();
      server.held[_post] = Completer();
      final harness = await _openDialog(tester, server: server);

      await tester.tap(_confirm);
      await tester.pump(const Duration(seconds: 1));
      await tester.ensureVisible(_blacklistButton);
      await tester.tap(_blacklistButton);
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(AlertDialog), findsNothing);
      expect(_writes(harness), hasLength(1));
      server.held.remove(_post)!.complete();
      await tester.pumpAndSettle();
      expect(_writes(harness), hasLength(1));
    });

    testWidgets('says no answer was had and does not send again', (
      tester,
    ) async {
      final server = _Server();
      server.routes[_post] = failedAnswer(const OutcomeUnknown());
      final harness = await _openDialog(tester, server: server);

      await _tap(tester, _confirm);

      expect(
        find.text(
          'No answer from Home in time. The request may still be running. It was not sent again. Refresh to see what changed.',
        ),
        findsOneWidget,
      );
      expect(_writes(harness), hasLength(1));
      await tester.pump(const Duration(minutes: 10));
      expect(_writes(harness), hasLength(1));
    });

    testWidgets('says a refusal in words and does not send again', (
      tester,
    ) async {
      final server = _Server();
      server.routes[_post] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
        body: recorded('blacklist_add_failed'),
      );
      final harness = await _openDialog(tester, server: server);

      await _tap(tester, _confirm);

      expect(find.textContaining('was deleted and blacklisted'), findsNothing);
      expect(
        find.textContaining('The server reported error 500.'),
        findsOneWidget,
      );
      expect(_writes(harness), hasLength(1));
    });

    testWidgets('reads everything again after a refusal, as a row may exist', (
      tester,
    ) async {
      final server = _Server();
      server.routes[_post] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );
      final harness = await _history(
        tester,
        server: _serving([_event(action: 2, subsId: 'one')], server),
      );
      await _tap(tester, find.text('Blacklist'));
      await _tap(tester, find.text('History'));
      await _tap(tester, _blacklistButton);
      harness.server.requests.clear();

      await _tap(tester, _confirm);

      final sent = harness.server.sent;
      final after = sent.sublist(sent.indexOf(_post) + 1);
      expect(
        after,
        containsAll(['GET movies/history', 'GET movies/blacklist']),
      );
    });

    testWidgets('does not offer the button again once the row shows it', (
      tester,
    ) async {
      final server = _Server();
      server.routes[_post] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );
      final harness = await _openDialog(tester, server: server);
      harness.server.routes['GET movies/history'] = jsonAnswer({
        'data': [_event(action: 2, subsId: 'one', blacklisted: true)],
        'total': 1,
      });

      await _tap(tester, _confirm);

      expect(_blacklistButton, findsNothing);
      expect(_writes(harness), hasLength(1));
    });

    testWidgets('can be asked again after a refusal, with a new confirmation', (
      tester,
    ) async {
      final server = _Server();
      server.routes[_post] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );
      final harness = await _openDialog(tester, server: server);
      await _tap(tester, _confirm);

      await _tap(tester, _blacklistButton);

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(_writes(harness), hasLength(1));
    });
  });

  group('on the page of a title', () {
    testWidgets('offers the button on its own history', (tester) async {
      await _open(
        tester,
        _movie2,
        server: _serving([_event(action: 2, subsId: 'one')]),
      );

      expect(_blacklistButton, findsOneWidget);
    });

    testWidgets('blacklists and reads the title again', (tester) async {
      final server = _Server();
      server.routes[_post] = noContent();
      final harness = await _open(
        tester,
        _movie2,
        server: _serving([_event(action: 2, subsId: 'one')], server),
      );
      await _tap(tester, _blacklistButton);
      harness.server.requests.clear();

      await _tap(tester, _confirm);

      expect(_writes(harness), hasLength(1));
      final sent = harness.server.sent;
      final after = sent.sublist(sent.indexOf(_post) + 1);
      expect(after, unorderedEquals(['GET movies', 'GET movies/history']));
      expect(
        find.textContaining('was deleted and blacklisted'),
        findsOneWidget,
      );
    });
  });

  testWidgets('keeps the no-answer note on the title after the reread', (
    tester,
  ) async {
    final server = _Server();
    server.routes[_post] = failedAnswer(const OutcomeUnknown());
    final harness = await _open(
      tester,
      _movie2,
      server: _serving([_event(action: 2, subsId: 'one')], server),
    );
    await _tap(tester, _blacklistButton);

    await _tap(tester, _confirm);

    final sent = harness.server.sent;
    expect(sent.sublist(sent.indexOf(_post) + 1), contains('GET movies'));
    expect(find.textContaining('No answer from Home'), findsWidgets);
    expect(find.widgetWithText(OutlinedButton, 'Refresh'), findsOneWidget);
  });

  for (final look in _Look.values) {
    for (final scale in const [2.0, 3.0]) {
      testWidgets('fits 320dp at ${scale * 100}% text: ${look.name}', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _history(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          look: look,
          server: _serving([_event(action: 2, subsId: 'one')]),
        );

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        tester.view.physicalSize = const Size(320, 12000);
        await tester.pumpAndSettle();
        await tester.tap(_blacklistButton);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsOneWidget);
        tester.view.physicalSize = const Size(320, 640);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  }
}
