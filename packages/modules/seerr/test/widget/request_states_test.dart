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
  String? createdAt,
}) {
  final wire = results('requests').first;
  return {
    ...wire,
    'id': id,
    'status': status,
    'is4k': is4k,
    'createdAt': ?createdAt,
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
    ItemStateColors.ofContext(tester.element(find.text('Metropolis').first))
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
      'Approved',
      ItemState.downloading,
      Icons.thumb_up_outlined,
    ),
    (
      'approved and processing with no download listed',
      2,
      3,
      'Approved',
      ItemState.downloading,
      Icons.thumb_up_outlined,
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
        expect(inList(word), findsOneWidget);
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

    testWidgets('says it is approved and not there when nothing is listed', (
      tester,
    ) async {
      await _open(tester, [_request(10, status: 2)]);

      expect(find.text('Approved. Not available yet.'), findsOneWidget);
      expect(find.textContaining('Radarr'), findsNothing);
      expect(find.textContaining('Sonarr'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('does not say it is not there beside Partly available', (
      tester,
    ) async {
      await _open(tester, [_request(10, status: 2, media: 4)]);

      expect(find.text('Partly available'), findsOneWidget);
      expect(find.text('Approved. Not available yet.'), findsNothing);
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
      expect(find.text('Approved. Not available yet.'), findsNothing);
      final fetchingTone = _tone(tester, ItemState.downloading);
      expect(
        find.descendant(
          of: _tinted(fetchingTone),
          matching: find.text('Approved, being fetched'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _tinted(fetchingTone),
          matching: find.byIcon(Icons.downloading),
        ),
        findsWidgets,
      );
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

    for (final (name, status, media) in [
      ('waiting', 1, 2),
      ('declined', 3, 2),
      ('failed', 4, 2),
      ('completed', 5, 5),
      ('completed and not there', 5, 2),
      ('approved and there', 2, 5),
      ('approved and removed', 2, 7),
    ]) {
      for (final listed in [false, true]) {
        testWidgets(
          'shows no progress or waiting line for a request that is $name, '
          '${listed ? 'with' : 'without'} entries',
          (tester) async {
            await _open(tester, [
              _request(
                10,
                status: status,
                media: media,
                fetching: listed ? [_entry()] : [],
              ),
            ]);

            expect(find.text('Approved. Not available yet.'), findsNothing);
            expect(find.textContaining('left'), findsNothing);
            expect(find.textContaining('%'), findsNothing);
            expect(find.byType(LinearProgressIndicator), findsNothing);
          },
        );
      }
    }

    testWidgets('never rounds a download that is not done up to 100%', (
      tester,
    ) async {
      await _open(tester, [
        _request(10, status: 2, fetching: [_entry(sizeLeft: 5)]),
      ]);

      expect(find.textContaining('99% · '), findsOneWidget);
      expect(find.textContaining('100%'), findsNothing);
    });

    testWidgets('takes the percent of the first entry, not of the others', (
      tester,
    ) async {
      await _open(tester, [
        _request(
          10,
          status: 2,
          fetching: [
            _entry(size: 400, sizeLeft: 100),
            _entry(size: 4000, sizeLeft: 4000),
          ],
        ),
      ]);

      expect(find.textContaining('75% · '), findsOneWidget);
    });

    testWidgets('words a camel case status of the download client', (
      tester,
    ) async {
      await _open(tester, [
        _request(
          10,
          status: 2,
          fetching: [_entry(status: 'downloadClientUnavailable')],
        ),
      ]);

      expect(
        find.textContaining('Status: download client unavailable'),
        findsOneWidget,
      );
    });

    testWidgets('says when it was requested and names nobody who decided', (
      tester,
    ) async {
      await _open(tester, [
        _request(10, status: 3, createdAt: '2026-11-26T12:00:00.000Z'),
        _request(11, status: 2, createdAt: '2026-11-26T12:00:00.000Z'),
      ]);

      expect(find.textContaining('Requested Thursday'), findsNWidgets(2));
      expect(find.textContaining(' by '), findsNWidgets(2));
      expect(find.textContaining('Declined by'), findsNothing);
      expect(find.textContaining('Approved by'), findsNothing);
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
                  createdAt: '2026-11-26T12:00:00.000Z',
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
    Map<String, Object?> info({
      required int status,
      int status4k = 1,
      List<Object?> requests = const [],
    }) => {
      'id': 4,
      'status': status,
      'status4k': status4k,
      'requests': requests,
    };

    FakeSeerr server(Map<String, Object?> mediaInfo) {
      final title = {
        'id': 19,
        'mediaType': 'movie',
        'title': 'Metropolis',
        'releaseDate': '1927-02-06',
        'mediaInfo': mediaInfo,
      };
      return FakeSeerr()
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
        ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
        ..set('GET api/v1/movie/19', json(title))
        ..set(
          'GET api/v1/discover/trending',
          json({
            'page': 1,
            'totalPages': 1,
            'results': [title],
          }),
        );
    }

    testWidgets('has one state for each variant', (tester) async {
      await openSeerr(tester, server(info(status: 5, status4k: 3)));

      final available = _tone(tester, ItemState.downloaded);
      final fetching = _tone(tester, ItemState.downloading);
      expect(
        find.descendant(of: _chip(available), matching: find.text('Available')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _chip(fetching),
          matching: find.text('4K: Approved'),
        ),
        findsOneWidget,
      );
    });

    for (final (name, requestStatus, note) in [
      ('declined', 3, 'Its newest request was declined'),
      ('failed', 4, 'Its newest request failed'),
    ]) {
      testWidgets('in a list is Available although the newest request $name', (
        tester,
      ) async {
        await openSeerr(
          tester,
          server(
            info(
              status: 5,
              requests: [
                {'id': 1, 'status': requestStatus, 'is4k': false},
              ],
            ),
          ),
        );

        final available = _tone(tester, ItemState.downloaded);
        expect(
          find.descendant(
            of: _chip(available),
            matching: find.text('Available'),
          ),
          findsOneWidget,
        );
        expect(find.text(note), findsOneWidget);
      });

      testWidgets('page is Available although the newest request $name', (
        tester,
      ) async {
        await openSeerr(
          tester,
          server(
            info(
              status: 5,
              requests: [
                {'id': 1, 'status': requestStatus, 'is4k': false},
              ],
            ),
          ),
          at: 'seerr/titles/movie/19',
        );

        final available = _tone(tester, ItemState.downloaded);
        expect(
          find.descendant(
            of: _chip(available),
            matching: find.text('Available'),
          ),
          findsOneWidget,
        );
        expect(find.text(note), findsOneWidget);
      });
    }

    testWidgets('in a list is Declined when it is not there', (tester) async {
      await openSeerr(
        tester,
        server(
          info(
            status: 1,
            requests: [
              {'id': 1, 'status': 3, 'is4k': false},
            ],
          ),
        ),
      );

      expect(find.text('Declined'), findsOneWidget);
      expect(find.textContaining('Its newest request'), findsNothing);
    });
  });
}

Finder _chip(StateTone tone) => find.byWidgetPredicate(
  (widget) =>
      widget is DecoratedBox &&
      widget.decoration is BoxDecoration &&
      (widget.decoration as BoxDecoration).color == tone.container,
);
