import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/seerr_module.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _series = DiscoveryRef(
  mediaType: DiscoveryMediaType.series,
  tmdbId: 1100,
);

const _failed = DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 653);

Map<String, Object?> _edited(
  Map<String, Object?> title, {
  int? requestStatus,
  int? mediaStatus,
  String? name,
}) {
  final info = Map<String, Object?>.from(
    title['mediaInfo']! as Map<String, Object?>,
  );
  final first =
      (info['requests']! as List<Object?>).first! as Map<String, Object?>;
  info['requests'] = [
    {
      ...first,
      'status': ?requestStatus,
      if (name != null)
        'requestedBy': {
          ...(first['requestedBy']! as Map<String, Object?>),
          'displayName': name,
        },
    },
  ];
  if (mediaStatus != null) info['status'] = mediaStatus;
  return {...title, 'mediaInfo': info};
}

FakeSeerr _server(Map<String, Object?> series) => FakeSeerr()
  ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
  ..set('GET api/v1/tv/1100', json(series))
  ..set('GET api/v1/movie/653', ok(fixture('movie_4k')));

Future<GoRouter> _show(
  WidgetTester tester,
  FakeSeerr http,
  DiscoveryRef ref, {
  String? service,
  Size size = const Size(400, 2000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final lookup = requests(http) as RequestLookup;
  final found = valueOf(await lookup.requestsOf(ref));
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [lookup.requestLines(found, service: service)],
          ),
        ),
      ),
      GoRoute(
        path: '/instances/:instanceId/seerr/titles/:mediaType/:tmdbId',
        builder: (context, state) => Scaffold(
          body: Text('Title page ${state.pathParameters['tmdbId']}'),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        theme: brightness == Brightness.light
            ? ArrTheme.light()
            : ArrTheme.dark(trueBlack: trueBlack),
        localizationsDelegates: const [
          SeerrLocalizations.delegate,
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
  return router;
}

StateTone _tone(WidgetTester tester, ItemState state) =>
    ItemStateColors.ofContext(
      tester.element(find.textContaining('Requested in Seerr')),
    ).of(state);

Finder _tinted(StateTone tone) => find.byWidgetPredicate(
  (widget) =>
      widget is DecoratedBox &&
      widget.decoration is BoxDecoration &&
      (widget.decoration as BoxDecoration).color == tone.container,
);

void main() {
  const states = <(String, int, int, String, ItemState, IconData)>[
    (
      'waiting',
      1,
      2,
      'Waiting for approval',
      ItemState.needsAttention,
      Icons.schedule,
    ),
    (
      'approved and not there',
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
    ('declined', 3, 2, 'Declined', ItemState.missing, Icons.block),
    ('failed', 4, 2, 'Failed', ItemState.missing, Icons.error_outline),
  ];

  group('the line on a series page (edited copies of the recording)', () {
    for (final (name, request, media, word, state, icon) in states) {
      testWidgets('is worded, iconed and coloured when it is $name', (
        tester,
      ) async {
        await _show(
          tester,
          _server(
            _edited(recorded('tv'), requestStatus: request, mediaStatus: media),
          ),
          _series,
        );

        final tone = _tone(tester, state);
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
  });

  group('the line on a series page (recorded)', () {
    testWidgets('says who requested it and in what state', (tester) async {
      await _show(tester, _server(recorded('tv')), _series);

      expect(find.text('Requested in Seerr by redacted-10'), findsOneWidget);
      expect(find.text('Waiting for approval'), findsOneWidget);
    });

    testWidgets('names the service when the profile has several', (
      tester,
    ) async {
      await _show(
        tester,
        _server(recorded('tv')),
        _series,
        service: 'Second Seerr',
      );

      expect(find.text('Second Seerr'), findsOneWidget);
    });

    testWidgets('names no service when the profile has one', (tester) async {
      await _show(tester, _server(recorded('tv')), _series);

      expect(find.text('Second Seerr'), findsNothing);
    });

    testWidgets('leaves out the requester it has no name for', (tester) async {
      await _show(
        tester,
        _server(_edited(recorded('tv'), name: '  ')),
        _series,
      );

      expect(find.text('Requested in Seerr'), findsOneWidget);
      expect(find.textContaining(' by '), findsNothing);
    });

    testWidgets('shows a requester name only as safe text', (tester) async {
      await _show(
        tester,
        _server(_edited(recorded('tv'), name: 'Ada\nLovelace\u0007')),
        _series,
      );

      expect(
        find.text('Requested in Seerr by Ada Lovelace\u{fffd}'),
        findsOneWidget,
      );
    });

    testWidgets('opens the Seerr title page when tapped', (tester) async {
      final router = await _show(tester, _server(recorded('tv')), _series);

      await tester.tap(find.text('Requested in Seerr by redacted-10'));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/instances/i1/seerr/titles/series/1100');
      expect(find.text('Title page 1100'), findsOneWidget);
    });

    testWidgets('reads as one line with the state and says where it opens', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _show(tester, _server(recorded('tv')), _series);

      final node = tester.getSemantics(
        find.text('Requested in Seerr by redacted-10'),
      );
      expect(node.label, contains('Requested in Seerr by redacted-10'));
      expect(node.label, contains('Waiting for approval'));
      expect(node.hint, 'Opens the title in Seerr');
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    });
  });

  group('the line on a series page that is there (edited copy)', () {
    testWidgets('says Available although its newest request was declined', (
      tester,
    ) async {
      await _show(
        tester,
        _server(_edited(recorded('tv'), requestStatus: 3, mediaStatus: 5)),
        _series,
      );

      expect(find.text('Available'), findsOneWidget);
      expect(find.text('Declined'), findsNothing);
    });
  });

  group('the line on a movie page (recorded)', () {
    testWidgets('takes the state of a request from the 4K state of the movie', (
      tester,
    ) async {
      final movie = recorded('movie_4k');
      final info = Map<String, Object?>.from(
        movie['mediaInfo']! as Map<String, Object?>,
      );
      final request =
          (info['requests']! as List<Object?>).first! as Map<String, Object?>;
      info
        ..['status4k'] = 5
        ..['requests'] = [
          {...request, 'status': 2},
        ];
      final http = _server(recorded('tv'))
        ..set('GET api/v1/movie/653', json({...movie, 'mediaInfo': info}));

      await _show(tester, http, _failed);

      expect(find.text('4K: Available'), findsOneWidget);
    });

    testWidgets('says 4K for a request of the 4K version', (tester) async {
      await _show(tester, _server(recorded('tv')), _failed);

      expect(find.text('4K: Failed'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });
  });

  group('the line fits', () {
    for (final (name, brightness, trueBlack) in [
      ('light', Brightness.light, false),
      ('dark', Brightness.dark, false),
      ('true black', Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('320 dp at $scale times text, $name', (tester) async {
          await _show(
            tester,
            _server(
              _edited(
                recorded('tv'),
                name: 'A requester with a rather long display name',
              ),
            ),
            _series,
            service: 'A Seerr with a rather long name',
            size: const Size(320, 4000),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          expectTextFits(find.textContaining('Requested in Seerr'));
          expectTextFits(find.text('Waiting for approval'));
          expectTextFits(find.text('A Seerr with a rather long name'));
          expect(
            tester.getSize(find.byType(InkWell).first).height,
            greaterThanOrEqualTo(48),
          );
        });
      }
    }
  });
}
