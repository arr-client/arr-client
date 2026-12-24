import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

class _Spy implements ArtworkLoader {
  _Spy({required this.allowed});

  final bool allowed;

  final given = <String>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    if (!allowed) return null;
    given.add('${image.instancePath}');
    return null;
  }
}

const _stamp = r'^Last read at ';

const _pageLine = 'This page could not be read again. Try again.';

Future<Screens> _offline(
  WidgetTester tester,
  ItemRef ref, {
  double textScale = 1,
  bool trueBlack = false,
  ArtworkLoader? artwork,
  bool artworkOff = false,
}) async {
  useScreenSize(tester, narrowWidth, 640);
  final server = named();
  final screens = Screens(server: server, artwork: artwork);
  if (artworkOff) screens.artworkAllowed.value = false;
  if (trueBlack) {
    screens
      ..theme = ArrTheme.dark(trueBlack: true)
      ..darkTheme = ArrTheme.dark(trueBlack: true);
  }
  final route = screens.harness.library.detailRoute(ref);
  await screens.open(tester, route, textScale: textScale);
  await screens.back(tester);
  server.goOffline();
  await screens.open(tester, route, textScale: textScale);
  return screens;
}

Color _iconColor(WidgetTester tester) =>
    tester.widget<Icon>(find.byIcon(Icons.cloud_off)).color!;

void main() {
  for (final isArtist in [true, false]) {
    final page = isArtist ? 'artist' : 'album';
    ItemRef ref() => isArtist ? artistRef(1) : albumRef(1);

    group('the $page page read again while offline', () {
      testWidgets('keeps what was saved, says when it was read and says why '
          'nothing can be changed', (tester) async {
        final handle = tester.ensureSemantics();
        await _offline(tester, ref());

        expect(find.bySemanticsLabel(RegExp(_stamp)), findsOneWidget);
        expect(find.textContaining('Read at'), findsOneWidget);
        expect(find.textContaining('Saved data from'), findsNothing);
        expect(
          find.text(
            'Showing what was saved. Changes are off until it is read again.',
          ),
          findsOneWidget,
        );
        expect(find.text(_pageLine), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        handle.dispose();
      });

      testWidgets('is quiet: the stamp is not announced, the words are, and '
          'nothing is in the error colour', (tester) async {
        final handle = tester.ensureSemantics();
        await _offline(tester, ref());

        final stamp = tester.getSemantics(
          find.bySemanticsLabel(RegExp(_stamp)),
        );
        expect(stamp.flagsCollection.isLiveRegion, isFalse);
        final line = tester.getSemantics(
          find.bySemanticsLabel(RegExp('^$_pageLine')),
        );
        expect(line.flagsCollection.isLiveRegion, isTrue);

        final context = tester.element(find.text(_pageLine));
        final muted = CinemaColors.of(context).textMuted;
        final error = Theme.of(context).colorScheme.error;
        expect(_iconColor(tester), muted);
        expect(_iconColor(tester), isNot(error));
        expect(tester.widget<Text>(find.text(_pageLine)).style?.color, muted);
        handle.dispose();
      });

      testWidgets('offers a Retry of 48 dp that reads the page again', (
        tester,
      ) async {
        final screens = await _offline(tester, ref());

        final retry = find.widgetWithText(TextButton, 'Retry');
        expect(retry, findsOneWidget);
        final size = tester.getSize(retry);
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));

        screens.server.always = null;
        await tester.tap(retry);
        await tester.pumpAndSettle();

        expect(find.text(_pageLine), findsNothing);
        expect(find.bySemanticsLabel(RegExp(_stamp)), findsNothing);
      });

      testWidgets('asks for no image when artwork is off', (tester) async {
        final spy = _Spy(allowed: false);
        await _offline(tester, ref(), artwork: spy, artworkOff: true);

        expect(find.text(_pageLine), findsOneWidget);
        expect(spy.given, isEmpty);
      });

      for (final trueBlack in [false, true]) {
        for (final scale in [1.0, 2.0, 3.0]) {
          testWidgets('fits at 320 dp and ${(scale * 100).round()}% text'
              '${trueBlack ? ', in true black' : ''}', (tester) async {
            final handle = tester.ensureSemantics();
            await _offline(
              tester,
              ref(),
              textScale: scale,
              trueBlack: trueBlack,
            );

            expectTextFits(find.text(_pageLine));
            expectTextFits(find.textContaining('Read at'));
            expect(find.text(_pageLine), findsOneWidget);
            await expectAccessibleThroughout(
              tester,
              bothThemes: !trueBlack,
              pages: 60,
            );
            expect(tester.takeException(), isNull);
            handle.dispose();
          });
        }
      }
    });
  }

  group('a section that could not be read', () {
    testWidgets('albums say so quietly and can be asked for again', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth, 900);
      final server = named();
      server.overrides['album'] = FakeLidarr.body('{}', status: 500);
      final screens = Screens(server: server);
      await screens.open(
        tester,
        screens.harness.library.detailRoute(artistRef(1)),
      );

      expect(find.text('Albums could not be read. Try again.'), findsOneWidget);
      expect(find.textContaining('The server reported error 500'), findsOne);
      final context = tester.element(find.byIcon(Icons.cloud_off));
      expect(_iconColor(tester), CinemaColors.of(context).textMuted);
      final retry = find.widgetWithText(TextButton, 'Retry albums');
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));

      server.overrides.clear();
      await tester.tap(retry);
      await tester.pumpAndSettle();

      expect(find.text('Albums could not be read. Try again.'), findsNothing);
      expect(find.text('First'), findsOneWidget);
    });

    testWidgets('tracks say so quietly and can be asked for again', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth, 900);
      final server = named();
      server.overrides['track'] = FakeLidarr.body('{}', status: 500);
      final screens = Screens(server: server);
      await screens.open(
        tester,
        screens.harness.library.detailRoute(albumRef(1)),
      );

      expect(find.text('Tracks could not be read. Try again.'), findsOneWidget);
      final context = tester.element(find.byIcon(Icons.cloud_off).first);
      expect(_iconColor(tester), CinemaColors.of(context).textMuted);
      final retry = find.widgetWithText(TextButton, 'Retry tracks');
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));

      server.overrides.clear();
      await tester.tap(retry);
      await tester.pumpAndSettle();

      expect(find.text('Tracks could not be read. Try again.'), findsNothing);
      expect(find.text('1. Song 1'), findsOneWidget);
    });

    for (final isArtist in [true, false]) {
      testWidgets(
        'history on the ${isArtist ? 'artist' : 'album'} page says so '
        'quietly and can be asked for again',
        (tester) async {
          useScreenSize(tester, narrowWidth, 4000);
          final server = named();
          server.overrides[isArtist ? 'history/artist' : 'history'] =
              FakeLidarr.body('{}', status: 500);
          final screens = Screens(server: server);
          await screens.open(
            tester,
            screens.harness.library.detailRoute(
              isArtist ? artistRef(1) : albumRef(1),
            ),
          );

          expect(find.text('History could not be loaded.'), findsOneWidget);
          final context = tester.element(find.byIcon(Icons.cloud_off));
          expect(_iconColor(tester), CinemaColors.of(context).textMuted);
          final retry = find.widgetWithText(TextButton, 'Retry history');
          expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));

          server.overrides.clear();
          await tester.tap(retry);
          await tester.pumpAndSettle();

          expect(find.text('History could not be loaded.'), findsNothing);
        },
      );
    }

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('fit at 320 dp and ${(scale * 100).round()}% text', (
        tester,
      ) async {
        useScreenSize(tester, narrowWidth, 900);
        final server = named();
        server.overrides['album'] = FakeLidarr.body('{}', status: 500);
        final screens = Screens(server: server);
        await screens.open(
          tester,
          screens.harness.library.detailRoute(artistRef(1)),
          textScale: scale,
        );

        await scrollTo(
          tester,
          find.text('Albums could not be read. Try again.'),
        );
        expectTextFits(find.text('Albums could not be read. Try again.'));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
