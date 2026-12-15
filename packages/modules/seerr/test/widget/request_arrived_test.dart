import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/19';
const _series = 'seerr/titles/series/1100';

Map<String, Object?> _movieWith({
  int status = 1,
  Object? by = 2,
  int media = 2,
}) {
  final wire = jsonDecode(fixture('movie_requested')) as Map<String, Object?>;
  final info = wire['mediaInfo']! as Map<String, Object?>;
  final request = {
    ...(info['requests']! as List<Object?>).first! as Map<String, Object?>,
  }..remove('requestedBy');
  return {
    ...wire,
    'id': 19,
    'mediaInfo': {
      ...info,
      'status': media,
      'requests': [
        {
          ...request,
          'status': status,
          if (by != null) 'requestedBy': {'id': by},
        },
      ],
    },
  };
}

FakeSeerr _server() => FakeSeerr()
  ..set('GET api/v1/auth/me', ok(fixture('auth_me_member')))
  ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set(
    'GET api/v1/movie/19',
    json({
      'id': 19,
      'title': 'Metropolis',
      'releaseDate': '1927-02-06',
      'mediaInfo': {
        'id': 4,
        'status': 1,
        'status4k': 1,
        'requests': <Object?>[],
      },
    }),
  )
  ..set(
    'GET api/v1/tv/1100',
    json({...recorded('tv'), 'name': 'A series', 'mediaInfo': null}),
  )
  ..set('POST api/v1/request', unsent(const OutcomeUnknown()));

Future<void> _open(
  WidgetTester tester,
  FakeSeerr server, {
  String at = _movie,
  Size size = const Size(400, 2400),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) async {
  final router = await openSeerr(
    tester,
    server,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
  );
  unawaited(router.push('/instances/i1/$at/request?is4k=false'));
  await settle(tester);
}

void main() {
  group('a request of unknown outcome', () {
    testWidgets('says it arrived once the title shows a request', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      server.set('GET api/v1/movie/19', ok(fixture('movie_requested')));

      await tapOn(tester, filledButton('Request movie'));

      expect(
        find.textContaining('arrived. The server now says: '),
        findsOneWidget,
      );
      expect(find.text('This has already been requested.'), findsNothing);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      expect(filledButton('Request movie'), findsNothing);
      expect(server.writes, hasLength(1));
    });

    for (final (status, word) in [
      (3, 'Request declined'),
      (5, 'Request completed'),
      (4, 'Request failed'),
    ]) {
      testWidgets('says it arrived with the status $word (edited copy)', (
        tester,
      ) async {
        final server = _server();
        await _open(tester, server);
        server.set(
          'GET api/v1/movie/19',
          json(_movieWith(status: status, media: status == 3 ? 1 : 2)),
        );

        await tapOn(tester, filledButton('Request movie'));

        expect(
          find.textContaining('arrived. The server now says: $word.'),
          findsOneWidget,
        );
        expect(
          find.textContaining('whether your last request arrived'),
          findsNothing,
        );
      });
    }

    testWidgets('sends again without asking once it is known to have arrived '
        '(edited copy)', (tester) async {
      final server = _server();
      await _open(tester, server);
      server.set('GET api/v1/movie/19', json(_movieWith(status: 3, media: 1)));
      await tapOn(tester, filledButton('Request movie'));

      await tapOn(tester, filledButton('Request movie'));

      expect(find.text('Send the request again?'), findsNothing);
      expect(server.writes, hasLength(2));
    });

    testWidgets('does not claim a request of another account (edited copy)', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      server.set('GET api/v1/movie/19', json(_movieWith(by: 9)));

      await tapOn(tester, filledButton('Request movie'));

      expect(find.textContaining('The server now'), findsNothing);
      expect(find.textContaining('arrived. The server'), findsNothing);
    });

    testWidgets('does not claim a request that existed before the send '
        '(edited copy)', (tester) async {
      final server = _server()
        ..set('GET api/v1/movie/19', json(_movieWith(status: 3, media: 1)));
      await _open(tester, server);

      await tapOn(tester, filledButton('Request movie'));

      expect(find.textContaining('The server now'), findsNothing);
      expect(
        find.textContaining('whether your last request arrived'),
        findsOneWidget,
      );
    });

    testWidgets('words it neutrally when the requester cannot be read '
        '(edited copy)', (tester) async {
      final server = _server();
      await _open(tester, server);
      server.set('GET api/v1/movie/19', json(_movieWith(by: null)));

      await tapOn(tester, filledButton('Request movie'));

      expect(
        find.textContaining('The server now shows a request for'),
        findsOneWidget,
      );
      expect(find.textContaining('arrived. The server'), findsNothing);
    });

    testWidgets('keeps the warning while the title shows no request', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);

      await tapOn(tester, filledButton('Request movie'));

      expect(find.textContaining('The server now'), findsNothing);
      expect(
        find.textContaining('whether your last request arrived'),
        findsOneWidget,
      );
      expect(filledButton('Request movie'), findsOneWidget);
    });

    testWidgets('says it arrived for a series (edited copy)', (tester) async {
      final server = _server();
      await _open(tester, server, at: _series);
      server.set(
        'GET api/v1/tv/1100',
        json({
          ...recorded('tv'),
          'name': 'A series',
          'mediaInfo': {
            'id': 5,
            'status': 2,
            'status4k': 1,
            'requests': [
              {
                'id': 8,
                'status': 1,
                'is4k': false,
                'requestedBy': {'id': 2},
              },
            ],
          },
        }),
      );
      await tapOn(tester, find.text('All seasons'));

      await tapOn(tester, filledButton('Request 2 seasons'));

      expect(
        find.textContaining('arrived. The server now says: '),
        findsOneWidget,
      );
    });

    testWidgets('says nothing of arrival without a lost request', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/movie/19', ok(fixture('movie_requested')));
      await _open(tester, server);

      expect(find.text('This has already been requested.'), findsOneWidget);
      expect(find.textContaining('The server now'), findsNothing);
    });
  });

  group('fits 320 dp at 200% and 300% text', () {
    final themes = {
      'light': (Brightness.light, false),
      'dark': (Brightness.dark, false),
      'true black': (Brightness.dark, true),
    };
    for (final MapEntry(key: name, value: (brightness, trueBlack))
        in themes.entries) {
      for (final scale in [2.0, 3.0]) {
        testWidgets('in the $name theme at $scale times', (tester) async {
          final server = _server();
          await _open(
            tester,
            server,
            size: const Size(320, 640),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
          );
          server.set('GET api/v1/movie/19', ok(fixture('movie_requested')));
          await tester.scrollUntilVisible(
            filledButton('Request movie'),
            100,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.ensureVisible(filledButton('Request movie'));
          await tester.pump();
          await tapOn(tester, filledButton('Request movie'));

          await tester.ensureVisible(
            find.textContaining('The server now says'),
          );
          expect(find.textContaining('The server now says'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
