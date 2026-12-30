import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

typedef _Map = Map<String, Object?>;

class _Sharer implements TextSharer {
  final shared = <String>[];

  @override
  Future<void> share(String text) async => shared.add(text);
}

FakeSeerr _server([void Function(_Map movie)? change]) {
  final movie = jsonDecode(fixture('movie_credits')) as _Map;
  change?.call(movie);
  return FakeSeerr()
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
    ..set('GET api/v1/settings/public', ok(fixture('settings_public')))
    ..set('GET api/v1/movie/155', json(movie))
    ..set('GET api/v1/movie/155/similar', ok(fixture('similar_movie')))
    ..set(
      'GET api/v1/movie/155/recommendations',
      ok(fixture('recommendations_movie')),
    );
}

Future<void> _open(
  WidgetTester tester,
  FakeSeerr server,
  _Sharer sharer, {
  double scale = 1,
  Size size = const Size(400, 3000),
  TextDirection direction = TextDirection.ltr,
  RecordingArtwork? artwork,
}) async {
  await openSeerr(
    tester,
    server,
    at: 'seerr/titles/movie/155',
    size: size,
    textScale: scale,
    artwork: artwork ?? RecordingArtwork(on: false),
    wrap: (child) => Directionality(
      textDirection: direction,
      child: TextSharerScope(sharer: sharer, child: child),
    ),
  );
}

void main() {
  testWidgets('Share sends the title, year, kind and the TMDB page', (
    tester,
  ) async {
    final sharer = _Sharer();
    await _open(
      tester,
      _server((movie) => movie['title'] = 'Batman Begins'),
      sharer,
    );

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(sharer.shared, hasLength(1));
    expect(
      sharer.shared.single,
      matches(
        RegExp(
          r'^Batman Begins \(\d{4}\) - a film\n'
          r'https://www\.themoviedb\.org/movie/155$',
        ),
      ),
    );
    expect(sharer.shared.single, isNot(contains('Home')));
    expect(sharer.shared.single, isNot(contains('http://')));
  });

  testWidgets('a title with no year leaves the year out', (tester) async {
    final sharer = _Sharer();
    await _open(
      tester,
      _server(
        (movie) => movie
          ..['title'] = 'Batman Begins'
          ..remove('releaseDate'),
      ),
      sharer,
    );

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(sharer.shared, [
      'Batman Begins - a film\nhttps://www.themoviedb.org/movie/155',
    ]);
  });

  testWidgets('the button is a labelled 48 dp target', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _server(), _Sharer());

    final size = tester.getSize(find.byType(ShareTitleButton));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(
      tester.getSemantics(find.byTooltip('Share title')).tooltip,
      'Share title',
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    for (final direction in TextDirection.values) {
      testWidgets('the app bar fits at 320 dp, text $scale, $direction', (
        tester,
      ) async {
        await _open(
          tester,
          _server(),
          _Sharer(),
          scale: scale,
          size: const Size(320, 800),
          direction: direction,
        );

        final rect = tester.getRect(find.byType(ShareTitleButton));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('sharing asks for no picture, with artwork off', (tester) async {
    final artwork = RecordingArtwork(on: false);
    final sharer = _Sharer();
    await _open(tester, _server(), sharer, artwork: artwork);
    expect(artwork.asked, isNotEmpty);
    final before = artwork.asked.length;

    await tester.tap(find.byTooltip('Share title'));
    await settle(tester);

    expect(artwork.asked.length, before);
    expect(sharer.shared, hasLength(1));
  });
}
