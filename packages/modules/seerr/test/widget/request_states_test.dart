import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

Map<String, Object?> _entry({
  num size = 1000,
  num sizeLeft = 550,
  String status = 'downloading',
  String timeLeft = '00:12:34',
}) => {
  'size': size,
  'sizeLeft': sizeLeft,
  'status': status,
  'timeLeft': timeLeft,
  'estimatedCompletionTime': '2026-12-12T09:00:00.000Z',
  'title': 'Secret.Release.Name-GROUP',
};

Map<String, Object?> _request(
  int id, {
  int status = 1,
  int media = 2,
  int media4k = 1,
  bool is4k = false,
  int tmdbId = 19,
  List<Object?> fetching = const [],
  List<Object?> fetching4k = const [],
  Map<String, Object?>? decidedBy,
  String? createdAt,
  String? updatedAt,
}) {
  final wire = results('requests').first;
  return {
    ...wire,
    'id': id,
    'status': status,
    'is4k': is4k,
    'createdAt': ?createdAt,
    'updatedAt': ?updatedAt,
    'modifiedBy': decidedBy,
    'media': {
      ...wire['media']! as Map<String, Object?>,
      'tmdbId': tmdbId,
      'mediaType': 'movie',
      'status': media,
      'status4k': media4k,
      'downloadStatus': fetching,
      'downloadStatus4k': fetching4k,
    },
    'requestedBy': {'id': 2, 'displayName': 'User 2'},
  };
}

FakeSeerr _server(List<Object?> requests) => FakeSeerr()
  ..set(
    'GET api/v1/auth/me',
    json({...recorded('auth_me_admin'), 'id': 1, 'permissions': 2}),
  )
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set(
    'GET api/v1/request',
    json({
      'pageInfo': {'pages': 1, 'pageSize': 20, 'results': requests.length},
      'results': requests,
    }),
  )
  ..set(
    'GET api/v1/movie/19',
    json({
      'id': 19,
      'title': 'Metropolis',
      'releaseDate': '1927-02-06',
      'mediaInfo': {
        'id': 4,
        'status': 2,
        'status4k': 1,
        'requests': <Object?>[],
      },
    }),
  );

Future<void> _open(
  WidgetTester tester,
  List<Object?> requests, {
  Size size = const Size(400, 2000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) => openSeerr(
  tester,
  _server(requests),
  at: 'seerr/requests',
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
);

StateTone _tone(WidgetTester tester, ItemState state) =>
    ItemStateColors.ofContext(tester.element(find.text('Metropolis')))
        .of(state);

Finder _tinted(StateTone tone) => find.byWidgetPredicate(
  (widget) => widget is ColoredBox && widget.color == tone.container,
);

void main() {
  const states = <(String, int, int, String, ItemState, IconData)>[
    (
      'pending',
      1,
      2,
      'Waiting for approval',
      ItemState.needsAttention,
      Icons.schedule,
    ),
    (
      'approved and not there yet',
      2,
      2,
      'Approved, being fetched',
      ItemState.downloading,
      Icons.downloading,
    ),
    (
      'approved and processing',
      2,
      3,
      'Approved, being fetched',
      ItemState.downloading,
      Icons.downloading,
    ),
    (
      'approved and there',
      2,
      5,
      'Available',
      ItemState.downloaded,
      Icons.check_circle,
    ),
    (
      'approved and partly there',
      2,
      4,
      'Partly available',
      ItemState.partial,
      Icons.incomplete_circle,
    ),
    ('declined', 3, 2, 'Declined', ItemState.missing, Icons.block),
    ('failed', 4, 2, 'Failed', ItemState.missing, Icons.error_outline),
    ('completed', 5, 5, 'Completed', ItemState.downloaded, Icons.check_circle),
    (
      'completed and partly there',
      5,
      4,
      'Partly available',
      ItemState.partial,
      Icons.incomplete_circle,
    ),
    (
      'approved and removed',
      2,
      7,
      'Removed',
      ItemState.unmonitored,
      Icons.delete_outline,
    ),
    (
      'approved and blocklisted',
      2,
      6,
      'Blocklisted',
      ItemState.unmonitored,
      Icons.block,
    ),
    (
      'of a status the app does not know',
      9,
      1,
      'Status unknown',
      ItemState.unmonitored,
      Icons.help_outline,
    ),
  ];

  group('a request row (edited copy of a recorded request)', () {
    for (final (name, status, media, word, state, icon) in states) {
      testWidgets('is coloured, worded and iconed when it is $name', (
        tester,
      ) async {
        await _open(tester, [_request(10, status: status, media: media)]);

        final tone = _tone(tester, state);
        expect(find.text(word), findsOneWidget);
        expect(
          find.descendant(of: _tinted(tone), matching: find.text(word)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: _tinted(tone), matching: find.byIcon(icon)),
          findsOneWidget,
        );
      });
    }

    testWidgets('puts the state first for a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, [_request(10, status: 3)]);

      final label = tester.getSemantics(find.text('Metropolis')).label;
      expect(label, startsWith('Declined'));
      expect(label, contains('Metropolis'));
      semantics.dispose();
    });

    testWidgets('says it waits for Radarr when nothing is being fetched', (
      tester,
    ) async {
      await _open(tester, [_request(10, status: 2)]);

      expect(find.text('Waiting for Radarr'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('says it waits for Sonarr for a series', (tester) async {
      final request = _request(10, status: 2);
      (request['media']! as Map<String, Object?>)['mediaType'] = 'tv';
      await _open(tester, [request]);

      expect(find.text('Waiting for Sonarr'), findsOneWidget);
    });

    testWidgets('shows percent, time left and status of the first entry', (
      tester,
    ) async {
      await _open(tester, [
        _request(
          10,
          status: 2,
          fetching: [
            _entry(),
            _entry(sizeLeft: 100, status: 'paused'),
          ],
        ),
      ]);

      expect(
        find.text('45% · 12 min left · Status: downloading'),
        findsOneWidget,
      );
      expect(find.text('Waiting for Radarr'), findsNothing);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, closeTo(0.45, 0.001));
      expect(bar.color, _tone(tester, ItemState.downloading).accent);
      expect(find.textContaining('Secret'), findsNothing);
      expect(find.textContaining('GROUP'), findsNothing);
    });

    testWidgets('reads the 4K list for a 4K request', (tester) async {
      await _open(tester, [
        _request(
          10,
          status: 2,
          is4k: true,
          media4k: 2,
          fetching: [_entry()],
          fetching4k: [_entry(sizeLeft: 200)],
        ),
      ]);

      expect(
        find.text('80% · 12 min left · Status: downloading'),
        findsOneWidget,
      );
    });

    testWidgets('reads only numbers and plain words of an entry', (
      tester,
    ) async {
      await _open(tester, [
        _request(
          10,
          status: 2,
          fetching: [_entry(size: 0, status: r'C:\movies\x', timeLeft: 'soon')],
        ),
      ]);

      expect(find.textContaining(r'C:\'), findsNothing);
      expect(find.textContaining('%'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows no progress for a request that is not fetching', (
      tester,
    ) async {
      await _open(tester, [
        _request(10, status: 3, fetching: [_entry()]),
        _request(11, status: 2, media: 5, fetching: [_entry()]),
      ]);

      expect(find.textContaining('left'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('says when it was requested and who decided', (tester) async {
      final admin = {'id': 1, 'displayName': 'Admin One'};
      await _open(tester, [
        _request(
          10,
          status: 3,
          decidedBy: admin,
          createdAt: '2026-11-26T12:00:00.000Z',
          updatedAt: '2026-11-28T12:00:00.000Z',
        ),
        _request(
          11,
          status: 2,
          decidedBy: admin,
          createdAt: '2026-11-26T12:00:00.000Z',
          updatedAt: '2026-11-29T12:00:00.000Z',
        ),
        _request(
          12,
          status: 1,
          decidedBy: admin,
          createdAt: '2026-11-26T12:00:00.000Z',
        ),
      ]);

      expect(find.textContaining('Requested Thursday'), findsNWidgets(3));
      expect(find.textContaining('Declined by Admin One, '), findsOneWidget);
      expect(find.textContaining('Approved by Admin One, '), findsOneWidget);
      expect(find.textContaining('Saturday, November 28'), findsOneWidget);
      expect(find.textContaining('Sunday, November 29'), findsOneWidget);
    });

    for (final (name, brightness, trueBlack) in [
      ('light', Brightness.light, false),
      ('dark', Brightness.dark, false),
      ('true black', Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('fits 320 dp at $scale times text, $name', (tester) async {
          await _open(
            tester,
            [
              for (final (index, entry) in states.indexed)
                _request(
                  index + 1,
                  status: entry.$2,
                  media: entry.$3,
                  fetching: entry.$2 == 2 && entry.$3 == 3 ? [_entry()] : [],
                  decidedBy: {'id': 1, 'displayName': 'Admin One'},
                  createdAt: '2026-11-26T12:00:00.000Z',
                  updatedAt: '2026-11-28T12:00:00.000Z',
                ),
            ],
            size: const Size(320, 30000),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          for (final entry in states) {
            final word = find.text(entry.$4).first;
            expectTextFits(word);
          }
        });
      }
    }
  });

  group('a title in a list (edited copy of a recorded title)', () {
    testWidgets('has one state for each variant', (tester) async {
      final server = FakeSeerr()
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
        ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
        ..set(
          'GET api/v1/discover/trending',
          json({
            'page': 1,
            'totalPages': 1,
            'results': [
              {
                'id': 19,
                'mediaType': 'movie',
                'title': 'Metropolis',
                'releaseDate': '1927-02-06',
                'mediaInfo': {
                  'id': 4,
                  'status': 5,
                  'status4k': 3,
                  'requests': <Object?>[],
                },
              },
            ],
          }),
        );
      await openSeerr(tester, server);

      final available = _tone(tester, ItemState.downloaded);
      final fetching = _tone(tester, ItemState.downloading);
      expect(
        find.descendant(of: _chip(available), matching: find.text('Available')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _chip(fetching),
          matching: find.text('4K: Approved, being fetched'),
        ),
        findsOneWidget,
      );
    });
  });
}

Finder _chip(StateTone tone) => find.byWidgetPredicate(
  (widget) =>
      widget is DecoratedBox &&
      widget.decoration is BoxDecoration &&
      (widget.decoration as BoxDecoration).color == tone.container,
);
