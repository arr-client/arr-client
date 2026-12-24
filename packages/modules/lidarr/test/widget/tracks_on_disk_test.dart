import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

List<Map<String, Object?>> _recorded(String version, String name) =>
    (jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync())!
            as List<Object?>)
        .cast<Map<String, Object?>>();

FakeLidarr _server(String version, int files, int tracks) {
  final server = FakeLidarr();
  server.artists
    ..clear()
    ..addAll(_recorded(version, 'artist'));
  server.albums
    ..clear()
    ..addAll(_recorded(version, 'album_artist_1'));
  server.tracks
    ..clear()
    ..addAll(_recorded(version, 'track_album_1'));
  server.trackFiles.clear();
  for (final record in [byId(server.artists, 1), byId(server.albums, 1)]) {
    (record['statistics']! as Map<String, Object?>)
      ..['trackFileCount'] = files
      ..['trackCount'] = tracks
      ..['totalTrackCount'] = tracks;
  }
  return server;
}

Iterable<LinearProgressIndicator> _bars(WidgetTester tester) => tester
    .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
    .where((bar) => bar.value != null);

ItemRef _ref(bool artist) => artist ? artistRef(1) : albumRef(1);

void main() {
  const versions = ['2.0.7.3849', '3.1.6.5079'];
  final cases = [
    (0, '0 of 12 tracks on disk', ItemState.partial),
    (5, '5 of 12 tracks on disk', ItemState.partial),
    (12, '12 of 12 tracks on disk', ItemState.downloaded),
  ];

  for (final version in versions) {
    for (final (files, words, state) in cases) {
      for (final isArtist in [true, false]) {
        final page = isArtist ? 'artist' : 'album';
        testWidgets('the $page page of Lidarr $version says "$words" with a '
            'bar in the ${state.name} tone', (tester) async {
          useScreenSize(tester, narrowWidth, 4000);
          final screens = Screens(server: _server(version, files, 12));
          final handle = tester.ensureSemantics();

          await screens.open(
            tester,
            screens.harness.library.detailRoute(_ref(isArtist)),
          );

          expect(find.text(words), findsOneWidget);
          final tone = state.tone(tester.element(find.text(words)));
          final bar = _bars(tester).single;
          expect(bar.value, files / 12);
          expect(bar.color, tone.accent);
          expect(bar.backgroundColor, tone.container);
          expect(find.bySemanticsLabel(words), findsOneWidget);
          handle.dispose();
        });
      }
    }

    for (final isArtist in [true, false]) {
      final page = isArtist ? 'artist' : 'album';
      testWidgets('the $page page of Lidarr $version has no bar without '
          'tracks', (tester) async {
        useScreenSize(tester, narrowWidth, 4000);
        final screens = Screens(server: _server(version, 0, 0));

        await screens.open(
          tester,
          screens.harness.library.detailRoute(_ref(isArtist)),
        );

        expect(find.textContaining('tracks on disk'), findsNothing);
        expect(_bars(tester), isEmpty);
      });
    }

    for (final isArtist in [true, false]) {
      final page = isArtist ? 'artist' : 'album';
      testWidgets('the $page page of Lidarr $version has no bar when the '
          'server sends no statistics', (tester) async {
        useScreenSize(tester, narrowWidth, 4000);
        final server = _server(version, 5, 12);
        byId(server.artists, 1).remove('statistics');
        byId(server.albums, 1).remove('statistics');
        final screens = Screens(server: server);

        await screens.open(
          tester,
          screens.harness.library.detailRoute(_ref(isArtist)),
        );

        expect(find.textContaining('tracks on disk'), findsNothing);
        expect(find.textContaining('0 of 0'), findsNothing);
        expect(_bars(tester), isEmpty);
        expect(tester.takeException(), isNull);
      });
    }

    for (final scale in [largestTextScale, 3.0]) {
      for (final isArtist in [true, false]) {
        for (final trueBlack in [false, true]) {
          final page = isArtist ? 'artist' : 'album';
          testWidgets(
            'the $page page of Lidarr $version with tracks on disk is '
            'accessible at 320 dp and ${(scale * 100).round()}% text'
            '${trueBlack ? ', in true black' : ''}',
            (tester) async {
              useScreenSize(tester, narrowWidth, 640);
              final screens = Screens(server: _server(version, 5, 12));
              if (trueBlack) {
                screens
                  ..theme = ArrTheme.dark(trueBlack: true)
                  ..darkTheme = ArrTheme.dark(trueBlack: true);
              }
              final handle = tester.ensureSemantics();

              await screens.open(
                tester,
                screens.harness.library.detailRoute(_ref(isArtist)),
                textScale: scale,
              );

              if (!isArtist) {
                await tester.scrollUntilVisible(
                  find.text('5 of 12 tracks on disk'),
                  200,
                  maxScrolls: 200,
                  scrollable: find.byType(Scrollable).last,
                );
                await tester.pumpAndSettle();
              }
              expect(find.text('5 of 12 tracks on disk'), findsOneWidget);
              await expectAccessibleThroughout(
                tester,
                bothThemes: !trueBlack,
                pages: 200,
              );
              handle.dispose();
            },
          );
        }
      }
    }
  }
}
