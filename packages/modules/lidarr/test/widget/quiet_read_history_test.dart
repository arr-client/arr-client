import 'dart:async';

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

const _plainLine = 'This page could not be read again. Try again.';

const _pageLine =
    'The server cannot be reached, so this page cannot be read again.';

const _signInLine = 'Sign in again to read this page.';

const _forbiddenLine = 'This account is not allowed to read this page.';

const _permissionLine =
    'This app is not allowed to use the local network, so this page cannot be '
    'read.';

Result<ServiceResponse, HttpError> _failing(ServiceFailure failure) =>
    Err(HttpError(failure));

Future<Screens> _offline(
  WidgetTester tester,
  ItemRef ref, {
  double textScale = 1,
  bool trueBlack = false,
  ArtworkLoader? artwork,
  bool artworkOff = false,
  Result<ServiceResponse, HttpError>? answer,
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
  if (answer == null) {
    server.goOffline();
  } else {
    server.always = answer;
  }
  await screens.open(tester, route, textScale: textScale);
  return screens;
}

Color _iconColor(WidgetTester tester) => tester
    .widget<Icon>(
      find.descendant(
        of: find.byType(QuietReadFailure),
        matching: find.byType(Icon),
      ),
    )
    .color!;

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
          find.text('Changes and searches wait until this is read again.'),
          findsOneWidget,
        );
        expect(find.textContaining(_pageLine), findsOneWidget);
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

        final context = tester.element(find.textContaining(_pageLine));
        final muted = CinemaColors.of(context).textMuted;
        final error = Theme.of(context).colorScheme.error;
        expect(_iconColor(tester), muted);
        expect(_iconColor(tester), isNot(error));
        expect(
          tester.widget<Text>(find.textContaining(_pageLine)).style?.color,
          muted,
        );
        handle.dispose();
      });

      testWidgets('shows no bar while the saved page is read again without a '
          'failure', (tester) async {
        useScreenSize(tester, narrowWidth, 640);
        final server = named();
        final screens = Screens(server: server);
        final route = screens.harness.library.detailRoute(ref());
        await screens.open(tester, route);
        await screens.back(tester);
        server.rereadGate = Completer<void>();
        await screens.open(tester, route, settle: false);
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.bySemanticsLabel(RegExp(_stamp)), findsOneWidget);
        expect(find.byType(QuietStaleNotice), findsOneWidget);
        expect(find.byType(QuietReadFailure), findsNothing);
        expect(
          find.descendant(
            of: find.byType(QuietStaleNotice),
            matching: find.byType(LinearProgressIndicator),
          ),
          findsNothing,
        );
        server.rereadGate!.complete();
        await tester.pumpAndSettle();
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
        await tester.ensureVisible(retry);
        await tester.tap(retry);
        await tester.pumpAndSettle();

        expect(find.textContaining(_pageLine), findsNothing);
        expect(find.bySemanticsLabel(RegExp(_stamp)), findsNothing);
      });

      testWidgets('asks for no image when artwork is off', (tester) async {
        final spy = _Spy(allowed: false);
        await _offline(tester, ref(), artwork: spy, artworkOff: true);

        expect(find.textContaining(_pageLine), findsOneWidget);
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

            expectTextFits(find.textContaining(_pageLine));
            expectTextFits(find.textContaining('Read at'));
            expect(find.textContaining(_pageLine), findsOneWidget);
            await expectAccessibleThroughout(
              tester,
              scrollable: find.byType(Scrollable).first,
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

  for (final isArtist in [true, false]) {
    final page = isArtist ? 'artist' : 'album';
    ItemRef ref() => isArtist ? artistRef(1) : albumRef(1);

    group(
      'the $page page whose re-read fails for a reason the user acts on',
      () {
        final cases = <(String, ServiceFailure, String, String)>[
          (
            'the sign-in is rejected',
            const AuthFailed(),
            _signInLine,
            'The sign-in was rejected',
          ),
          (
            'the account may not read it',
            const Forbidden(),
            _forbiddenLine,
            'does not allow this account',
          ),
          (
            'the local network is not allowed',
            const PermissionDenied(),
            _permissionLine,
            'local network',
          ),
          (
            'the server does not answer',
            const Unreachable(),
            _pageLine,
            'The server did not answer',
          ),
          ('the host name is not found', const DnsFailure(), _pageLine, ''),
        ];
        for (final (name, failure, lead, reason) in cases) {
          testWidgets('says plainly that $name, quietly, with the reason and a '
              '48 dp Retry', (tester) async {
            final handle = tester.ensureSemantics();
            await _offline(tester, ref(), answer: _failing(failure));

            expect(find.textContaining(lead), findsOneWidget);
            expect(find.textContaining(_plainLine), findsNothing);
            if (reason.isNotEmpty) {
              expect(find.textContaining(reason), findsWidgets);
            }
            final line = tester.getSemantics(
              find.bySemanticsLabel(RegExp('^${RegExp.escape(lead)}')),
            );
            expect(line.flagsCollection.isLiveRegion, isTrue);
            final context = tester.element(find.textContaining(lead));
            expect(_iconColor(tester), CinemaColors.of(context).textMuted);
            expect(
              tester.widget<Text>(find.textContaining(lead)).style?.color,
              CinemaColors.of(context).textMuted,
            );
            expect(
              tester.getSize(find.widgetWithText(TextButton, 'Retry')).height,
              greaterThanOrEqualTo(48),
            );
            expect(find.bySemanticsLabel(RegExp(_stamp)), findsOneWidget);
            handle.dispose();
          });
        }

        testWidgets('names the forbidden lead and not the sign-in line', (
          tester,
        ) async {
          await _offline(tester, ref(), answer: _failing(const Forbidden()));

          expect(find.textContaining(_forbiddenLine), findsOneWidget);
          expect(find.textContaining(_signInLine), findsNothing);
          expect(find.textContaining(_plainLine), findsNothing);
        });

        testWidgets('shows the cloud for a server that does not answer', (
          tester,
        ) async {
          await _offline(tester, ref());

          expect(find.byIcon(Icons.cloud_off), findsOneWidget);
          expect(find.byIcon(Icons.lock_outline), findsNothing);
        });

        testWidgets('keeps the plain lead for a read that merely failed', (
          tester,
        ) async {
          await _offline(
            tester,
            ref(),
            answer: FakeLidarr.body('{}', status: 500),
          );

          expect(find.textContaining(_plainLine), findsOneWidget);
          expect(find.textContaining(_pageLine), findsNothing);
          expect(find.textContaining(_signInLine), findsNothing);
        });
      },
    );
  }

  group('a section that could not be read for a reason the user acts on', () {
    final sections = <(String, ItemRef, String, String)>[
      ('albums', artistRef(1), 'album', 'Retry albums'),
      ('tracks', albumRef(1), 'track', 'Retry tracks'),
      ('artist history', artistRef(1), 'history/artist', 'Retry history'),
      ('album history', albumRef(1), 'history', 'Retry history'),
    ];
    final kinds = <(String, ServiceFailure, String, String)>[
      ('a rejected sign-in', const AuthFailed(), _signInLine, 'was rejected'),
      (
        'an account that may not read it',
        const Forbidden(),
        _forbiddenLine,
        'does not allow this account',
      ),
      (
        'a server that does not answer',
        const Unreachable(),
        _pageLine,
        'did not answer',
      ),
    ];
    for (final (name, ref, path, retryLabel) in sections) {
      for (final (kind, failure, lead, reason) in kinds) {
        testWidgets('$name with $kind says so plainly and quietly', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          useScreenSize(tester, narrowWidth, 4000);
          final server = named();
          server.overrides[path] = _failing(failure);
          final screens = Screens(server: server);
          await screens.open(tester, screens.harness.library.detailRoute(ref));

          expect(find.textContaining(lead), findsOneWidget);
          expect(find.textContaining(_plainLine), findsNothing);
          expect(find.textContaining(reason), findsWidgets);
          final context = tester.element(find.textContaining(lead));
          final muted = CinemaColors.of(context).textMuted;
          expect(_iconColor(tester), muted);
          expect(
            tester.widget<Text>(find.textContaining(lead)).style?.color,
            muted,
          );
          final line = tester.getSemantics(
            find.bySemanticsLabel(RegExp(RegExp.escape(lead))),
          );
          expect(line.flagsCollection.isLiveRegion, isTrue);
          final retry = find.widgetWithText(TextButton, retryLabel);
          expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
          handle.dispose();
        });
      }
    }
  });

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

      expect(
        find.textContaining('Albums could not be read. Try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('The server reported error 500'), findsOne);
      final context = tester.element(find.byType(QuietReadFailure));
      expect(_iconColor(tester), CinemaColors.of(context).textMuted);
      final retry = find.widgetWithText(TextButton, 'Retry albums');
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));

      server.overrides.clear();
      await tester.tap(retry);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Albums could not be read. Try again.'),
        findsNothing,
      );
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

      expect(
        find.textContaining('Tracks could not be read. Try again.'),
        findsOneWidget,
      );
      final context = tester.element(find.byType(QuietReadFailure).first);
      expect(_iconColor(tester), CinemaColors.of(context).textMuted);
      final retry = find.widgetWithText(TextButton, 'Retry tracks');
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));

      server.overrides.clear();
      await tester.tap(retry);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Tracks could not be read. Try again.'),
        findsNothing,
      );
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

          expect(
            find.textContaining('History could not be read. Try again.'),
            findsOneWidget,
          );
          final context = tester.element(find.byType(QuietReadFailure));
          expect(_iconColor(tester), CinemaColors.of(context).textMuted);
          final retry = find.widgetWithText(TextButton, 'Retry history');
          expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));

          server.overrides.clear();
          await tester.tap(retry);
          await tester.pumpAndSettle();

          expect(
            find.textContaining('History could not be read. Try again.'),
            findsNothing,
          );
        },
      );
    }

    final sections = <(String, ItemRef, String, String)>[
      ('albums', artistRef(1), 'album', 'Albums could not be read. Try again.'),
      ('tracks', albumRef(1), 'track', 'Tracks could not be read. Try again.'),
      (
        'artist history',
        artistRef(1),
        'history/artist',
        'History could not be read. Try again.',
      ),
      (
        'album history',
        albumRef(1),
        'history',
        'History could not be read. Try again.',
      ),
    ];
    for (final (name, ref, path, line) in sections) {
      for (final trueBlack in [false, true]) {
        for (final scale in [1.0, 2.0, 3.0]) {
          testWidgets('the $name failure fits at 320 dp and '
              '${(scale * 100).round()}% text'
              '${trueBlack ? ', in true black' : ', in light and dark'}', (
            tester,
          ) async {
            final handle = tester.ensureSemantics();
            useScreenSize(tester, narrowWidth, 900);
            final server = named();
            server.overrides[path] = FakeLidarr.body('{}', status: 500);
            final screens = Screens(server: server);
            if (trueBlack) {
              screens
                ..theme = ArrTheme.dark(trueBlack: true)
                ..darkTheme = ArrTheme.dark(trueBlack: true);
            }
            await screens.open(
              tester,
              screens.harness.library.detailRoute(ref),
              textScale: scale,
            );

            await scrollTo(tester, find.textContaining(line));
            expectTextFits(find.textContaining(line));
            await expectAccessibleThroughout(
              tester,
              scrollable: find.byType(Scrollable).first,
              bothThemes: !trueBlack,
              pages: 60,
            );
            expect(tester.takeException(), isNull);
            handle.dispose();
          });
        }
      }
    }
  });
}
