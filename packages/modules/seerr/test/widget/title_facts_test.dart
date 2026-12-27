import 'dart:ui' as ui;

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:seerr/src/screens/title_facts.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/155';
const _show = 'seerr/titles/series/1396';
const _requested = 'seerr/titles/movie/10331';

class _Browser extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <(String, PreferredLaunchMode)>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode));
    return true;
  }
}

_Browser _browser() {
  final browser = _Browser();
  final before = UrlLauncherPlatform.instance;
  UrlLauncherPlatform.instance = browser;
  addTearDown(() => UrlLauncherPlatform.instance = before);
  return browser;
}

Map<String, Object?> _map(Object? value) => value! as Map<String, Object?>;

FakeSeerr _server({
  Product product = Product.seerr,
  Map<String, Object?> Function(Map<String, Object?>)? movie,
  Map<String, Object?> Function(Map<String, Object?>)? show,
}) {
  final server = FakeSeerr(product: product)
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin', product)))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used', product)));
  if (product == Product.overseerr) {
    server.set(
      'GET api/v1/movie/10331',
      ok(fixture('movie_requested', product)),
    );
    return server;
  }
  final film = recorded('movie_credits', product);
  server.set('GET api/v1/movie/155', json(movie == null ? film : movie(film)));
  final series = recorded(
    product == Product.seerr ? 'tv_credits' : 'tv',
    product,
  );
  server.set(
    'GET api/v1/tv/${series['id']}',
    json(show == null ? series : show(series)),
  );
  return server;
}

String _day(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

String _long(String start) =>
    '$start ${List.filled(25, 'and so it goes on').join(' ')} the end.';

Future<void> _open(
  WidgetTester tester,
  FakeSeerr server, {
  String at = _movie,
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  RecordingArtwork? artwork,
  DateTime? now,
}) async {
  await openSeerr(
    tester,
    server,
    at: at,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    artwork: artwork,
    overrides: [
      if (now != null) titleClockProvider.overrideWithValue(() => now),
    ],
  );
}

Finder _images() =>
    find.descendant(of: find.byType(ListView), matching: find.byType(Image));

bool _isImage(SemanticsNode node) =>
    node.getSemanticsData().flagsCollection.isImage;

void main() {
  group('the facts of a title', () {
    testWidgets(
      'a movie shows tagline, genres, running time, release and synopsis',
      (tester) async {
        final wire = recorded('movie_credits');
        await _open(tester, _server());

        expect(find.text(wire['tagline']! as String), findsOneWidget);
        for (final genre in wire['genres']! as List<Object?>) {
          expect(
            find.widgetWithText(ActionChip, _map(genre)['name']! as String),
            findsOneWidget,
          );
        }
        expect(find.text('2 h 32 min'), findsOneWidget);
        expect(find.text('Released Jul 16, 2008'), findsOneWidget);
        expect(find.text('Synopsis'), findsOneWidget);
        expect(find.text(wire['overview']! as String), findsOneWidget);
        expect(find.textContaining('null'), findsNothing);
        expect(find.text('Show more'), findsNothing);
      },
    );

    testWidgets(
      'a series shows its words and no running time the server omits',
      (tester) async {
        final wire = recorded('tv_credits');
        await _open(tester, _server(), at: _show);

        expect(find.text(wire['tagline']! as String), findsOneWidget);
        expect(find.text(wire['overview']! as String), findsOneWidget);
        expect(find.text('Ended'), findsOneWidget);
        expect(find.textContaining(' min'), findsNothing);
        expect(find.textContaining('null'), findsNothing);
      },
    );

    testWidgets(
      'on an edited copy of the recorded answer, a series with an episode length says so',
      (tester) async {
        await _open(
          tester,
          _server(
            show: (wire) => {
              ...wire,
              'episodeRunTime': [47],
            },
          ),
          at: _show,
        );

        expect(find.text('47 min an episode'), findsOneWidget);
      },
    );

    testWidgets('Jellyseerr shows the facts of its recorded movie and series', (
      tester,
    ) async {
      final film = recorded('movie_credits', Product.jellyseerr);
      await _open(tester, _server(product: Product.jellyseerr));
      expect(find.text(film['overview']! as String), findsOneWidget);
      expect(find.text('2 h 32 min'), findsOneWidget);

      final series = recorded('tv', Product.jellyseerr);
      await _open(
        tester,
        _server(product: Product.jellyseerr),
        at: 'seerr/titles/series/${series['id']}',
      );
      expect(find.text(series['overview']! as String), findsOneWidget);
      expect(find.text('Ended'), findsOneWidget);
    });

    testWidgets('Overseerr, which sends only part of it, hides the rest', (
      tester,
    ) async {
      final wire = recorded('movie_requested', Product.overseerr);
      await _open(tester, _server(product: Product.overseerr), at: _requested);

      expect(find.text(wire['overview']! as String), findsOneWidget);
      expect(find.text('Synopsis'), findsOneWidget);
      expect(find.byType(ActionChip), findsNothing);
      expect(find.textContaining(' min'), findsNothing);
      expect(find.textContaining('null'), findsNothing);
    });

    testWidgets(
      'on an edited copy of the recorded answer, a title with none of the fields shows none of the lines',
      (tester) async {
        await _open(
          tester,
          _server(
            movie: (wire) => {
              ...wire,
              'overview': null,
              'tagline': null,
              'genres': null,
              'productionCompanies': null,
              'runtime': null,
              'status': null,
              'releaseDate': null,
              'backdropPath': null,
              'relatedVideos': null,
            },
          ),
        );

        expect(find.text('Synopsis'), findsNothing);
        expect(find.byType(ActionChip), findsNothing);
        expect(find.textContaining(' min'), findsNothing);
        expect(find.byIcon(Icons.event_available), findsNothing);
        expect(find.byIcon(Icons.event), findsNothing);
        expect(find.textContaining('null'), findsNothing);
        expect(find.byIcon(Icons.play_circle_outline), findsNothing);
      },
    );

    testWidgets('the poster of a title is the end of the Discover Hero', (
      tester,
    ) async {
      await _open(tester, _server());

      expect(tester.widget<Hero>(find.byType(Hero)).tag, (
        'title-poster',
        DiscoveryMediaType.movie,
        155,
      ));
    });

    testWidgets('each page shows the synopsis of its own title', (
      tester,
    ) async {
      final film = recorded('movie_credits');
      final series = recorded('tv_credits');
      final server = _server();
      await _open(tester, server);
      expect(find.text(film['overview']! as String), findsOneWidget);
      expect(find.text(series['overview']! as String), findsNothing);
      expect(find.text(series['tagline']! as String), findsNothing);

      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      router.go('/instances/i1/$_show');
      await settle(tester);

      expect(find.text(series['overview']! as String), findsOneWidget);
      expect(find.text(film['overview']! as String), findsNothing);
      expect(find.text(film['tagline']! as String), findsNothing);
    });
  });

  group('the release line, on an edited copy of the recorded answer', () {
    final today = DateTime(2026, 3, 28);

    Future<void> release(
      WidgetTester tester,
      String status,
      DateTime? day, {
      bool series = false,
    }) => _open(
      tester,
      series
          ? _server(
              show: (wire) => {
                ...wire,
                'status': status,
                'firstAirDate': day == null ? null : _day(day),
              },
            )
          : _server(
              movie: (wire) => {
                ...wire,
                'status': status,
                'releaseDate': day == null ? null : _day(day),
              },
            ),
      at: series ? _show : _movie,
      now: today,
    );

    testWidgets('says a title that is to come, with the days left', (
      tester,
    ) async {
      final day = DateTime(2026, 3, 28 + 29);
      await release(tester, 'Planned', day);

      expect(
        find.textContaining(RegExp(r'^Releases .*\(in 29 days\)$')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.event), findsOneWidget);
    });

    testWidgets('counts calendar days across a spring-forward day', (
      tester,
    ) async {
      await _open(
        tester,
        _server(
          movie: (wire) => {
            ...wire,
            'status': 'Planned',
            'releaseDate': '2026-04-26',
          },
        ),
        now: DateTime(2026, 3, 28, 13, 30),
      );

      expect(find.textContaining('(in 29 days)'), findsOneWidget);
    });

    testWidgets('says tomorrow across a spring-forward day', (tester) async {
      await _open(
        tester,
        _server(
          movie: (wire) => {
            ...wire,
            'status': 'Planned',
            'releaseDate': '2026-03-30',
          },
        ),
        now: DateTime(2026, 3, 29, 23, 30),
      );

      expect(find.textContaining('(tomorrow)'), findsOneWidget);
    });

    testWidgets('counts calendar days across a fall-back day', (tester) async {
      await _open(
        tester,
        _server(
          movie: (wire) => {
            ...wire,
            'status': 'Planned',
            'releaseDate': '2026-11-22',
          },
        ),
        now: DateTime(2026, 10, 24, 22),
      );

      expect(find.textContaining('(in 29 days)'), findsOneWidget);
    });

    testWidgets('says tomorrow in words', (tester) async {
      await release(tester, 'Planned', DateTime(2026, 3, 28 + 1));
      expect(find.textContaining('(tomorrow)'), findsOneWidget);
    });

    testWidgets('says a title in production, whatever its date', (
      tester,
    ) async {
      await release(tester, 'Post Production', DateTime(2026, 3, 28 + 90));

      expect(find.text('In production'), findsOneWidget);
      expect(find.byIcon(Icons.construction), findsOneWidget);
    });

    testWidgets('says a cancelled title', (tester) async {
      await release(tester, 'Canceled', DateTime(2020));

      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.byIcon(Icons.block), findsOneWidget);
    });

    testWidgets('says a series that is airing and one that has ended', (
      tester,
    ) async {
      await release(
        tester,
        'Returning Series',
        DateTime(2019, 3, 3),
        series: true,
      );
      expect(find.text('Airing since Mar 3, 2019'), findsOneWidget);
      expect(find.byIcon(Icons.live_tv), findsOneWidget);

      await release(tester, 'Ended', DateTime(2019, 3, 3), series: true);
      expect(find.text('Ended'), findsOneWidget);
      expect(find.byIcon(Icons.event_busy), findsOneWidget);
    });

    testWidgets('says planned with no day, and shows nothing for no news', (
      tester,
    ) async {
      await release(tester, 'Planned', null);
      expect(find.text('Planned, no release day yet'), findsOneWidget);

      await release(tester, 'Something new', null);
      expect(find.byIcon(Icons.event), findsNothing);
      expect(find.byIcon(Icons.event_available), findsNothing);
    });
  });

  group('a long synopsis, on an edited copy of the recorded answer', () {
    for (final (brightness, trueBlack) in [
      (Brightness.light, false),
      (Brightness.dark, false),
      (Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets(
          'folds, opens with a 48 dp button and fits, $brightness, true '
          'black $trueBlack, at $scale',
          (tester) async {
            final text = _long('Start');
            await _open(
              tester,
              _server(movie: (wire) => {...wire, 'overview': text}),
              size: const Size(320, 9000),
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
            );
            final page = tester.element(find.byType(Scaffold).first);
            final surface = Theme.of(page).colorScheme.surface;
            if (brightness == Brightness.dark) {
              expect(surface.computeLuminance(), lessThan(0.05));
            }
            if (trueBlack) expect(surface, const Color(0xFF000000));

            final body = find.text(text);
            expect(body, findsOneWidget);
            expect(tester.widget<Text>(body).maxLines, 4);
            expect(find.text('Show more'), findsOneWidget);
            expect(
              tester
                  .getSize(find.widgetWithText(TextButton, 'Show more'))
                  .height,
              greaterThanOrEqualTo(48),
            );

            await tapOn(tester, find.text('Show more'));

            expect(tester.takeException(), isNull);
            expect(tester.widget<Text>(find.text(text)).maxLines, isNull);
            final paragraph = tester.renderObject<RenderParagraph>(
              find.text(text),
            );
            expect(paragraph.didExceedMaxLines, isFalse);
            expectTextFits(find.text(text));
            expect(find.text('Show less'), findsOneWidget);
            expect(
              tester
                  .getSize(find.widgetWithText(TextButton, 'Show less'))
                  .height,
              greaterThanOrEqualTo(48),
            );

            await tapOn(tester, find.text('Show less'));
            expect(tester.widget<Text>(find.text(text)).maxLines, 4);
          },
        );
      }
    }

    testWidgets('the button is named for TalkBack and says if it is open', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(
        tester,
        _server(movie: (wire) => {...wire, 'overview': _long('Start')}),
        size: const Size(320, 3000),
        textScale: 3,
      );

      final node = tester.getSemantics(
        find.widgetWithText(TextButton, 'Show more'),
      );
      expect(node.label, 'Show more');
      expect(node.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
      handle.dispose();
    });
  });

  group('the backdrop', () {
    testWidgets('is asked of the artwork loader and shown as a banner', (
      tester,
    ) async {
      final artwork = RecordingArtwork(on: true);
      await _open(tester, _server(), artwork: artwork);

      final backdrop = artwork.asked.where(
        (image) => image.type == MediaImageType.fanart,
      );
      expect(backdrop, hasLength(1));
      expect(
        backdrop.single.instancePath ?? backdrop.single.remoteUrl?.path,
        endsWith(recorded('movie_credits')['backdropPath']! as String),
      );
      expect(find.byType(TitleHeader), findsOneWidget);
      expect(
        tester.widget<TitleHeader>(find.byType(TitleHeader)).backdrop,
        isNotNull,
      );
    });

    testWidgets('with artwork off shows no banner and asks for no picture', (
      tester,
    ) async {
      final artwork = RecordingArtwork(on: false);
      await _open(tester, _server(), artwork: artwork);

      expect(find.byType(TitleHeader), findsOneWidget);
      expect(
        tester.widget<TitleHeader>(find.byType(TitleHeader)).backdrop,
        isNull,
      );
      expect(_images(), findsNothing);
      expect(
        find.text(recorded('movie_credits')['overview']! as String),
        findsOneWidget,
      );
      expect(find.text('Synopsis'), findsOneWidget);
    });

    testWidgets(
      'on an edited copy of the recorded answer, a title with no backdrop never asks for one',
      (tester) async {
        final artwork = RecordingArtwork(on: true);
        await _open(
          tester,
          _server(movie: (wire) => {...wire, 'backdropPath': null}),
          artwork: artwork,
        );

        expect(
          tester.widget<TitleHeader>(find.byType(TitleHeader)).backdrop,
          isNull,
        );
        expect(
          artwork.asked.where((image) => image.type == MediaImageType.fanart),
          isEmpty,
        );
      },
    );

    testWidgets(
      'on an edited copy of the recorded answer, a backdrop path that is no path is not asked for',
      (tester) async {
        final artwork = RecordingArtwork(on: true);
        await _open(
          tester,
          _server(
            movie: (wire) => {
              ...wire,
              'backdropPath': 'https://evil.example/x.jpg',
            },
          ),
          artwork: artwork,
        );

        expect(
          tester.widget<TitleHeader>(find.byType(TitleHeader)).backdrop,
          isNull,
        );
        expect(
          artwork.asked.where((image) => image.type == MediaImageType.fanart),
          isEmpty,
        );
      },
    );

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('the header fits 320 dp at $scale', (tester) async {
        await _open(
          tester,
          _server(),
          size: const Size(320, 3000),
          textScale: scale,
          artwork: RecordingArtwork(on: true),
        );

        expect(tester.takeException(), isNull);
        final header = tester.getRect(find.byType(TitleHeader));
        expect(header.left, greaterThanOrEqualTo(0));
        expect(header.right, lessThanOrEqualTo(320));
        final title = tester.getRect(
          find.text(recorded('movie_credits')['title']! as String).last,
        );
        expect(title.left, greaterThanOrEqualTo(header.left));
        expect(title.right, lessThanOrEqualTo(header.right));
        expect(title.bottom, lessThanOrEqualTo(header.bottom));
      });
    }

    testWidgets('caps the banner at 420 dp on a wide screen', (tester) async {
      await _open(
        tester,
        _server(),
        size: const Size(900, 3000),
        artwork: RecordingArtwork(on: true),
      );

      final banner = tester.getRect(find.byType(Image).first);
      expect(banner.width, greaterThan(800));
      expect(banner.height, TitleHeader.maxBackdropHeight);
    });

    testWidgets('is decorative: no image in the screen reader tree', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(), artwork: RecordingArtwork(on: true));

      final root = tester.getSemantics(find.byType(Scaffold).first);
      var images = 0;
      void visit(SemanticsNode node) {
        if (_isImage(node)) images++;
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(root);
      expect(images, 0);
      expect(
        find.ancestor(
          of: find.byType(Image).first,
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      handle.dispose();
    });
  });

  group('for the screen reader', () {
    testWidgets('names the title and the synopsis as headings and the genres', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final wire = recorded('movie_credits');
      await _open(tester, _server());

      expect(
        tester.getSemantics(find.text('Synopsis')),
        isSemantics(label: 'Synopsis', isHeader: true),
      );
      final name = wire['title']! as String;
      expect(
        tester.getSemantics(find.text(name).last),
        isSemantics(label: name, isHeader: true),
      );
      expect(find.bySemanticsLabel('Genres'), findsOneWidget);
      handle.dispose();
    });
  });

  group('the trailer', () {
    testWidgets('is not offered for the sites the recorded answer names', (
      tester,
    ) async {
      await _open(tester, _server());

      expect(find.textContaining('YouTube'), findsNothing);
      expect(find.byIcon(Icons.play_circle_outline), findsNothing);
    });

    testWidgets(
      'on an edited copy of the recorded answer, a video on another site is not offered',
      (tester) async {
        await _open(
          tester,
          _server(
            movie: (wire) => {
              ...wire,
              'relatedVideos': [video('Trailer', 'abcDEF_123', site: 'Vimeo')],
            },
          ),
        );

        expect(find.byIcon(Icons.play_circle_outline), findsNothing);
      },
    );

    testWidgets(
      'on an edited copy of the recorded answer, asks first and then opens a YouTube trailer outside the app',
      (tester) async {
        final browser = _browser();
        await _open(
          tester,
          _server(
            movie: (wire) => {
              ...wire,
              'relatedVideos': [
                video('Teaser', 'abcDEF_123'),
                video('Trailer', 'zyxWVU-987'),
              ],
            },
          ),
        );
        expect(find.text('Watch the trailer on YouTube'), findsOneWidget);
        expect(find.text('Watch the teaser on YouTube'), findsOneWidget);
        expect(
          tester
              .getSize(
                find.widgetWithText(
                  OutlinedButton,
                  'Watch the trailer on YouTube',
                ),
              )
              .height,
          greaterThanOrEqualTo(48),
        );

        await tapOn(tester, find.text('Watch the trailer on YouTube'));
        expect(find.text('Open YouTube?'), findsOneWidget);
        expect(browser.opened, isEmpty);

        await tapOn(tester, find.text('Cancel'));
        expect(browser.opened, isEmpty);

        await tapOn(tester, find.text('Watch the trailer on YouTube'));
        await tapOn(tester, find.widgetWithText(FilledButton, 'Open'));

        expect(browser.opened, [
          (
            'https://www.youtube.com/watch?v=zyxWVU-987',
            PreferredLaunchMode.externalApplication,
          ),
        ]);
      },
    );
  });

  group('on a narrow screen with large text, on an edited copy of the recorded answer', () {
    for (final (brightness, trueBlack) in [
      (Brightness.light, false),
      (Brightness.dark, false),
      (Brightness.dark, true),
    ]) {
      for (final scale in [2.0, 3.0]) {
        testWidgets(
          'every line fits and the page is accessible, $brightness, true '
          'black $trueBlack, at $scale',
          (tester) async {
            await _open(
              tester,
              _server(
                movie: (wire) => {
                  ...wire,
                  'overview': _long('Start'),
                  'relatedVideos': [video('Trailer', 'zyxWVU-987')],
                },
              ),
              size: const Size(320, 9000),
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
              artwork: RecordingArtwork(on: true),
            );

            expect(tester.takeException(), isNull);
            final page = tester.element(find.byType(Scaffold).first);
            final surface = Theme.of(page).colorScheme.surface;
            if (brightness == Brightness.dark) {
              expect(surface.computeLuminance(), lessThan(0.05));
            }
            if (trueBlack) expect(surface, const Color(0xFF000000));
            expectTextFits(
              find.text(recorded('movie_credits')['tagline']! as String),
            );
            expectTextFits(find.text('2 h 32 min'));
            expectTextFits(find.text('Released Jul 16, 2008'));
            expectTextFits(find.text('Watch the trailer on YouTube'));
            await expectAccessibleThroughout(tester, bothThemes: false);
          },
        );
      }
    }
  });
}

Map<String, Object?> video(
  String type,
  String key, {
  String site = 'YouTube',
}) => {
  ..._map((recorded('movie_credits')['relatedVideos']! as List<Object?>).first),
  'site': site,
  'type': type,
  'key': key,
};
