import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../contract/library_support.dart';

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

class _Pictures implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==',
    ),
  );
}

class _Browser extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <(String, PreferredLaunchMode)>[];
  var works = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode));
    return works;
  }
}

_Browser _browser() {
  final browser = _Browser();
  final before = UrlLauncherPlatform.instance;
  UrlLauncherPlatform.instance = browser;
  addTearDown(() => UrlLauncherPlatform.instance = before);
  return browser;
}

Map<String, Object?> _movie([Map<String, Object?> changes = const {}]) => {
  ...fixture('movie_1')! as Map<String, Object?>,
  'title': 'The Long Voyage Home',
  'youTubeTrailerId': 'dQw4w9WgXcQ',
  ...changes,
};

Map<String, Object?> _bare([Map<String, Object?> changes = const {}]) => {
  'id': 1,
  'title': 'The Long Voyage Home',
  'sortTitle': 'long voyage home',
  'monitored': true,
  'hasFile': true,
  ...changes,
};

Harness _harness(Map<String, Object?> movie) => Harness(
  FakeRadarr()
    ..answers['api/v3/movie/1'] = jsonAnswer(movie)
    ..answers['api/v3/credit'] = jsonAnswer(<Object>[])
    ..answers['api/v3/extrafile'] = jsonAnswer(<Object>[]),
);

Future<void> _show(
  WidgetTester tester,
  Harness harness, {
  double width = 412,
  double height = 800,
  double scale = 1,
  ThemeData? theme,
  ArtworkLoader? artwork,
}) async {
  useScreenSize(tester, width, height);
  final context = harness.context;
  final instance = InstanceContext(
    instance: context.instance,
    http: context.http,
    artwork: artwork ?? _NoArtwork(),
    navigator: context.navigator,
    cache: context.cache,
    logger: context.logger,
  );
  final screen = RadarrModule().routes().first;
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      child: MaterialApp(
        theme: theme ?? ArrTheme.light(),
        localizationsDelegates: const [
          RadarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) =>
              screen.builder(context, instance, {'movieId': '1'}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final (name, artwork) in [
    ('with a backdrop', _Pictures() as ArtworkLoader),
    ('without one', _NoArtwork()),
  ]) {
    testWidgets('the search button is in the first 640 dp, $name', (
      tester,
    ) async {
      await _show(
        tester,
        _harness(_movie({'hasFile': false, 'movieFile': null})),
        width: 360,
        height: 640,
        artwork: artwork,
      );

      final button = tester.getRect(
        find.widgetWithText(FilledButton, 'Search automatically'),
      );
      expect(button.bottom, lessThanOrEqualTo(520));
    });
  }

  for (final (wire, word, icon, meaning, tone) in [
    (
      'tba',
      'To be announced',
      Icons.hourglass_empty,
      'The movie has no release announced yet.',
      ItemStateColors.light.unreleased,
    ),
    (
      'announced',
      'Announced',
      Icons.campaign_outlined,
      'The movie is announced and has not reached cinemas yet.',
      ItemStateColors.light.unreleased,
    ),
    (
      'inCinemas',
      'In cinemas',
      Icons.theaters_outlined,
      'The movie is showing in cinemas and has no digital or physical '
          'release yet.',
      ItemStateColors.light.onAir,
    ),
    (
      'released',
      'Released',
      Icons.event_available_outlined,
      'The movie has had its digital or physical release.',
      ItemStateColors.light.unmonitored,
    ),
    (
      'deleted',
      'Deleted',
      Icons.delete_outline,
      'The movie was removed from the metadata source.',
      ItemStateColors.light.missing,
    ),
  ]) {
    testWidgets('the status $wire shows as a chip with an icon and a word', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _show(tester, _harness(_movie({'status': wire})));

      final chip = find.descendant(
        of: find.byType(StateChip),
        matching: find.text(word),
      );
      expect(chip, findsOneWidget);
      expect(
        tester
            .widget<StateChip>(
              find.ancestor(of: chip, matching: find.byType(StateChip)),
            )
            .tone,
        tone,
      );
      expect(
        find.descendant(
          of: find.byType(StateChip),
          matching: find.byIcon(icon),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Status: $word. Tap for what it means.')),
        findsOneWidget,
      );

      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.text(meaning), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text(meaning), findsNothing);
      semantics.dispose();
    });
  }

  testWidgets('a status the app does not know shows no chip', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(tester, _harness(_movie({'status': 'someFutureStatus'})));

    expect(find.textContaining('Tap for what it means'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Status: ')), findsNothing);
    semantics.dispose();
  });

  testWidgets('the status chip is a 48 dp target', (tester) async {
    await _show(tester, _harness(_movie({'status': 'announced'})));

    final size = tester.getSize(
      find.ancestor(of: find.text('Announced'), matching: find.byType(InkWell)),
    );

    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets('shows the language, the collection and the availability', (
    tester,
  ) async {
    await _show(
      tester,
      _harness(
        _movie({
          'originalLanguage': {'id': 4, 'name': 'German'},
          'collection': {'title': 'The Voyage Collection', 'tmdbId': 5},
          'minimumAvailability': 'inCinemas',
          'tags': [1, 2],
        }),
      ),
    );

    expect(find.text('Original language: German'), findsOneWidget);
    expect(find.text('Collection: The Voyage Collection'), findsOneWidget);
    await _scrollTo(tester, find.text('Minimum availability'));
    expect(find.text('Minimum availability'), findsOneWidget);
    expect(find.text('In cinemas'), findsWidgets);
    expect(find.text('Tags'), findsOneWidget);
    expect(find.text('redacted-222, redacted-221'), findsOneWidget);
  });

  testWidgets('leaves out what the server does not send', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(tester, _harness(_bare()));

    expect(find.textContaining('Original language'), findsNothing);
    expect(find.textContaining('Collection'), findsNothing);
    expect(find.text('Links'), findsNothing);
    expect(find.textContaining('Alternate titles'), findsNothing);
    expect(find.text('Minimum availability'), findsNothing);
    expect(find.text('Tags'), findsNothing);
    expect(find.textContaining('Tap for what it means'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a collection without a title and a language without a name '
      'are left out', (tester) async {
    await _show(
      tester,
      _harness(
        _bare({
          'originalLanguage': {'id': 4},
          'collection': {'tmdbId': 5},
        }),
      ),
    );

    expect(find.textContaining('Original language'), findsNothing);
    expect(find.textContaining('Collection'), findsNothing);
  });

  testWidgets('a tag the server does not list is left out', (tester) async {
    await _show(
      tester,
      _harness(
        _bare({
          'tags': [9],
        }),
      ),
    );

    expect(find.text('Tags'), findsNothing);
  });

  group('links', () {
    testWidgets('open the pages of TMDb, IMDb and Trakt and the trailer', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final browser = _browser();
      await _show(
        tester,
        _harness(_movie({'tmdbId': 653, 'imdbId': 'tt0013442'})),
      );

      await _scrollTo(tester, find.text('Links'));
      expect(find.text('Links'), findsOneWidget);
      expect(find.bySemanticsLabel('Open TMDb in the browser'), findsOneWidget);
      expect(find.bySemanticsLabel('Open IMDb in the browser'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Open Trakt in the browser'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Watch the trailer on YouTube'),
        findsOneWidget,
      );
      for (final name in ['TMDb', 'IMDb', 'Trakt', 'Trailer']) {
        await _scrollTo(tester, find.text(name));
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
      }

      expect(browser.opened, [
        (
          'https://www.themoviedb.org/movie/653',
          PreferredLaunchMode.externalApplication,
        ),
        (
          'https://www.imdb.com/title/tt0013442/',
          PreferredLaunchMode.externalApplication,
        ),
        (
          'https://trakt.tv/search/tmdb/653?id_type=movie',
          PreferredLaunchMode.externalApplication,
        ),
        (
          'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
          PreferredLaunchMode.externalApplication,
        ),
      ]);
      semantics.dispose();
    });

    testWidgets('a link whose id is not well formed is not shown', (
      tester,
    ) async {
      await _show(
        tester,
        _harness(
          _movie({
            'tmdbId': 0,
            'imdbId': 'tt0013442/../x',
            'youTubeTrailerId': 'dQw4w9WgXcQ&x=1',
          }),
        ),
      );

      expect(find.text('Links'), findsNothing);
      expect(find.text('TMDb'), findsNothing);
      expect(find.text('IMDb'), findsNothing);
      expect(find.text('Trakt'), findsNothing);
      expect(find.text('Trailer'), findsNothing);
    });

    testWidgets('only the ids the server sent make links', (tester) async {
      await _show(
        tester,
        _harness(
          _movie({'tmdbId': 653, 'imdbId': null, 'youTubeTrailerId': ''}),
        ),
      );

      await _scrollTo(tester, find.text('TMDb'));
      expect(find.text('TMDb'), findsOneWidget);
      expect(find.text('Trakt'), findsOneWidget);
      expect(find.text('IMDb'), findsNothing);
      expect(find.text('Trailer'), findsNothing);
    });

    testWidgets('say so when no browser opened one', (tester) async {
      final browser = _browser()..works = false;
      await _show(tester, _harness(_movie({'tmdbId': 653})));

      await _scrollTo(tester, find.text('TMDb'));
      await tester.tap(find.text('TMDb'));
      await tester.pumpAndSettle();

      expect(browser.opened, hasLength(1));
      expect(
        find.text(
          'The link could not be opened: https://www.themoviedb.org/movie/653',
        ),
        findsOneWidget,
      );
    });

    testWidgets('are 48 dp targets', (tester) async {
      await _show(tester, _harness(_movie({'tmdbId': 653})));

      for (final name in ['TMDb', 'Trakt', 'Trailer']) {
        await _scrollTo(tester, find.text(name));
        final size = tester.getSize(
          find.ancestor(
            of: find.text(name),
            matching: find.byType(OutlinedButton),
          ),
        );
        expect(size.height, greaterThanOrEqualTo(48), reason: name);
        expect(size.width, greaterThanOrEqualTo(48), reason: name);
      }
    });
  });

  group('alternate titles', () {
    testWidgets('open from a button that says how many there are', (
      tester,
    ) async {
      await _show(
        tester,
        _harness(
          _bare({
            'alternateTitles': [
              {'title': 'Die Heimreise'},
              {'title': 'Le Long Voyage'},
              {'title': ''},
            ],
          }),
        ),
      );

      await _scrollTo(tester, find.text('Alternate titles (2)'));
      expect(find.text('Alternate titles (2)'), findsOneWidget);
      await tester.tap(find.text('Alternate titles (2)'));
      await tester.pumpAndSettle();

      expect(find.text('Die Heimreise'), findsOneWidget);
      expect(find.text('Le Long Voyage'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Die Heimreise'), findsNothing);
    });

    testWidgets('open and close with three hundred long titles at 200% text '
        'on 320 dp', (tester) async {
      await _show(
        tester,
        _harness(
          _bare({
            'alternateTitles': [
              for (var i = 0; i < 300; i++)
                {
                  'title':
                      'Die außerordentlich lange Heimreise des Reisenden '
                      'durch die weite Welt $i',
                },
            ],
          }),
        ),
        width: narrowWidth,
        scale: largestTextScale,
      );

      await _scrollTo(tester, find.text('Alternate titles (300)'));
      await tester.tap(find.text('Alternate titles (300)'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Close'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Close'), findsNothing);
    });

    testWidgets('are not offered when there are none', (tester) async {
      await _show(tester, _harness(_bare({'alternateTitles': <Object>[]})));

      expect(find.textContaining('Alternate titles'), findsNothing);
    });
  });

  group('the missing file', () {
    Map<String, Object?> missing([Map<String, Object?> changes = const {}]) =>
        _bare({
          'hasFile': false,
          'monitored': true,
          'isAvailable': true,
          'status': 'released',
          ...changes,
        });

    Harness withoutFile(Map<String, Object?> movie) {
      final harness = _harness(movie);
      harness.server.answers['api/v3/moviefile'] = jsonAnswer(<Object>[]);
      return harness;
    }

    testWidgets('shows a Missing line with an icon and the word by the file', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _show(tester, withoutFile(missing()));

      await _scrollTo(tester, find.text('No file'));
      final heading = tester.getTopLeft(find.text('File')).dy;
      final line = find.ancestor(
        of: find.text('Missing'),
        matching: find.byType(StateChip),
      );
      expect(line, findsOneWidget);
      expect(tester.getTopLeft(line).dy, greaterThan(heading));
      expect(
        find.descendant(of: line, matching: find.byIcon(Icons.error_outline)),
        findsOneWidget,
      );
      expect(find.text('No file'), findsOneWidget);
      semantics.dispose();
    });

    for (final (name, changes) in [
      ('not monitored', {'monitored': false}),
      ('not yet available', {'isAvailable': false}),
    ]) {
      testWidgets('is not shown for a movie $name', (tester) async {
        await _show(tester, withoutFile(missing(changes)));

        await _scrollTo(tester, find.text('No file'));
        expect(find.text('Missing'), findsNothing);
        expect(find.text('No file'), findsOneWidget);
      });
    }

    testWidgets('is not shown for a movie with a file', (tester) async {
      await _show(tester, _harness(_movie()));

      expect(find.text('Missing'), findsNothing);
    });
  });

  for (final (width, scale) in [
    (narrowWidth, largestTextScale),
    (412.0, 1.0),
  ]) {
    for (final (theme, mode) in [
      (ArrTheme.light(), 'light'),
      (ArrTheme.dark(), 'dark'),
      (ArrTheme.dark(trueBlack: true), 'true black'),
    ]) {
      testWidgets('the whole header is accessible at $scale x on $width dp, '
          '$mode', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = _harness(
          _movie({
            'status': 'inCinemas',
            'originalLanguage': {'id': 4, 'name': 'German'},
            'collection': {
              'title': 'The Extraordinarily Long Voyage Collection',
            },
            'tmdbId': 653,
            'imdbId': 'tt0013442',
            'minimumAvailability': 'announced',
            'tags': [1, 2],
          }),
        );
        await _show(tester, harness, width: width, scale: scale, theme: theme);

        await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
        semantics.dispose();
      });

      testWidgets('a missing movie is accessible at $scale x on $width dp, '
          '$mode', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = _harness(
          _bare({
            'hasFile': false,
            'isAvailable': true,
            'status': 'released',
            'alternateTitles': [
              {'title': 'Die Heimreise'},
            ],
          }),
        )..server.answers['api/v3/moviefile'] = jsonAnswer(<Object>[]);
        await _show(tester, harness, width: width, scale: scale, theme: theme);

        await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
        semantics.dispose();
      });
    }
  }

  for (final (width, scale) in [
    (narrowWidth, largestTextScale),
    (412.0, 1.0),
  ]) {
    for (final (theme, mode) in [
      (ArrTheme.light(), 'light'),
      (ArrTheme.dark(), 'dark'),
      (ArrTheme.dark(trueBlack: true), 'true black'),
    ]) {
      testWidgets('the alternate titles sheet is accessible with long and '
          'many titles at $scale x on $width dp, $mode', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = _harness(
          _bare({
            'alternateTitles': [
              for (var i = 0; i < 12; i++)
                {
                  'title':
                      'Die außerordentlich lange Heimreise des Reisenden '
                      'durch die weite Welt $i',
                },
            ],
          }),
        );
        await _show(tester, harness, width: width, scale: scale, theme: theme);
        await _scrollTo(tester, find.text('Alternate titles (12)'));
        await tester.tap(find.text('Alternate titles (12)'));
        await tester.pumpAndSettle();

        expect(find.text('Close'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
        semantics.dispose();
      });

      testWidgets('the details are accessible with a long availability and '
          'long tags at $scale x on $width dp, $mode', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = _harness(
          _movie({
            'status': 'tba',
            'minimumAvailability': 'tba',
            'tags': [1, 2],
          }),
        );
        harness.server.answers['api/v3/tag'] = jsonAnswer([
          {
            'id': 1,
            'label':
                'an-extraordinarily-long-tag-without-any-place-to-break-'
                'at-all-1',
          },
          {
            'id': 2,
            'label':
                'another-extraordinarily-long-tag-without-any-place-to-'
                'break-at-all-2',
          },
        ]);
        await _show(tester, harness, width: width, scale: scale, theme: theme);

        expect(find.text('To be announced'), findsWidgets);
        await _scrollTo(tester, find.text('Tags'));
        await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
        semantics.dispose();
      });
    }
  }
}
