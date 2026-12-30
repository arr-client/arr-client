import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

class _Asking implements ArtworkLoader {
  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return null;
  }
}

const _secretPath = '/mnt/secret-share/Music/Mezzanine';

const _mbid = '1e2e5a30-ca7a-3a9b-a1bf-9a1ae1c1a1a1';

Screens _screens({
  ArtworkLoader? artwork,
  void Function(Map<String, Object?> album)? change,
}) {
  final screens = Screens(server: named(), artwork: artwork);
  final album = byId(screens.server.albums, 1)
    ..['title'] = 'Mezzanine'
    ..['releaseDate'] = '1998-04-20T00:00:00Z'
    ..['links'] = [
      {'name': 'evil', 'url': 'https://evil.example/?apikey=SECRET-KEY'},
      {
        'name': 'musicbrainz',
        'url': 'https://musicbrainz.org/release-group/$_mbid?x=SECRET-KEY',
      },
    ];
  album['path'] = _secretPath;
  change?.call(album);
  return screens;
}

Future<void> _open(WidgetTester tester, Screens screens, {double scale = 1}) =>
    screens.open(
      tester,
      screens.harness.library.detailRoute(albumRef(1)),
      textScale: scale,
    );

void main() {
  testWidgets('Share sends the title, year, kind and the MusicBrainz page', (
    tester,
  ) async {
    final screens = _screens();
    await _open(tester, screens);

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(screens.sharer.shared, [
      'Mezzanine (1998) - an album\n'
          'https://musicbrainz.org/release-group/$_mbid',
    ]);
    for (final secret in [
      _secretPath,
      'secret-share',
      'SECRET',
      'evil',
      'Home',
    ]) {
      expect(screens.sharer.shared.single, isNot(contains(secret)));
    }
  });

  testWidgets('an album with no year and no public page is its name alone', (
    tester,
  ) async {
    final screens = _screens(
      change: (album) => album
        ..remove('releaseDate')
        ..remove('year')
        ..remove('links'),
    );
    await _open(tester, screens);

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(screens.sharer.shared, ['Mezzanine']);
  });

  testWidgets('the button is a labelled 48 dp target', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _screens());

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
        useScreenSize(tester, 320, 800);
        final screens = _screens()..textDirection = direction;
        await _open(tester, screens, scale: scale);

        final rect = tester.getRect(find.byType(ShareTitleButton));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('sharing asks for no picture, with artwork off', (tester) async {
    final asking = _Asking();
    final screens = _screens(artwork: asking);
    await _open(tester, screens);
    expect(asking.asked, isNotEmpty);
    final before = asking.asked.length;

    await tester.tap(find.byTooltip('Share title'));
    await tester.pumpAndSettle();

    expect(asking.asked.length, before);
    expect(screens.sharer.shared, hasLength(1));
  });

  testWidgets('an album deleted on the server has no Share button', (
    tester,
  ) async {
    final screens = _screens();
    await _open(tester, screens);
    expect(find.byTooltip('Share title'), findsOneWidget);
    await screens.back(tester);
    screens.server.albums.removeWhere((record) => record['id'] == 1);

    await _open(tester, screens);

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Share title'), findsNothing);
  });

  testWidgets('an album found gone while it is shown loses its Share button', (
    tester,
  ) async {
    final screens = _screens();
    await _open(tester, screens);
    expect(find.byTooltip('Share title'), findsOneWidget);
    screens.server.albums.removeWhere((record) => record['id'] == 1);

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Share title'), findsNothing);
  });
}
