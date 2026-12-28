library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/support.dart';
import '../../../text_fits.dart';
import '../../home/support.dart' show ArtworkSpy;
import 'support.dart';

const _interval = Duration(seconds: 4);

QueueEpisode _episode({
  int season = 2,
  int number = 5,
  List<MediaImage> images = const [],
}) => QueueEpisode(seasonNumber: season, episodeNumber: number, images: images);

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

ImageProvider<Object> _unwrapped(ImageProvider<Object> image) =>
    image is ResizeImage ? _unwrapped(image.imageProvider) : image;

List<ImageProvider<Object>> _imagesIn(WidgetTester tester) {
  final found = <ImageProvider<Object>>[];
  for (final widget in tester.allWidgets) {
    switch (widget) {
      case Image(:final image):
        found.add(_unwrapped(image));
      case FadeInImage(:final image):
        found.add(_unwrapped(image));
      case DecoratedBox(decoration: BoxDecoration(image: final image?)):
        found.add(_unwrapped(image.image));
      case Container(decoration: BoxDecoration(image: final image?)):
        found.add(_unwrapped(image.image));
    }
  }
  return found;
}

void main() {
  late QueueModule module;
  late TestApp app;
  late FakeQueue films;

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(400, 1200),
    bool controlled = true,
    List<String> others = const [],
  }) async {
    useScreen(tester, size);
    module = QueueModule(controlled: controlled);
    films = module.of('Films');
    app = await TestApp.start(tester, modules: [module]);
    await app.add(module, 'Films');
    for (final name in others) {
      await app.add(module, name);
    }
  }

  Future<void> open(WidgetTester tester) async {
    await app.pump(tester);
    await go(tester, 'Activity');
  }

  Finder row(String title) => find.widgetWithText(ListTile, title);

  Finder written(Finder of) => find.descendant(
    of: of,
    matching: find.byElementPredicate(
      (element) =>
          element.widget is Text &&
          element.findAncestorWidgetOfExactType<StateLeading>() == null,
    ),
  );

  List<String> texts(Finder of) => [
    for (final element in written(of).evaluate())
      (element.widget as Text).data ?? '',
  ];

  double barOf(WidgetTester tester, Finder of) => tester
      .widget<LinearProgressIndicator>(
        find.descendant(of: of, matching: find.byType(LinearProgressIndicator)),
      )
      .value!;

  group('an Activity row', () {
    testWidgets('is a name, one bar and one line, nothing else', (
      tester,
    ) async {
      await start(tester);
      films.items = [
        entry(
          1,
          'Show.S02E05.1080p',
          episode: _episode(),
          progress: 0.4,
          eta: const Duration(minutes: 12),
          details: const QueueDetails(
            indexer: 'An Indexer',
            languages: ['English'],
            customFormatScore: 10,
          ),
        ),
      ];

      await open(tester);

      final tile = row('Show.S02E05.1080p');
      expect(texts(tile), ['Show.S02E05.1080p', 'S02E05', 'Ready in 12 min']);
      expect(
        find.descendant(
          of: tile,
          matching: find.byType(LinearProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(barOf(tester, tile), 0.4);
      for (final gone in [
        'WEBDL-1080p',
        'Torrents',
        'Films',
        'An Indexer',
        'English',
        'Downloading',
      ]) {
        expect(find.textContaining(gone), findsNothing, reason: gone);
      }
      await app.stop(tester);
    });

    testWidgets('a movie is a name and one line, with its bar', (tester) async {
      await start(tester);
      films.items = [
        entry(
          1,
          'Dune.2021.1080p',
          movie: const QueueMovie(title: 'Dune', year: 2021),
          progress: 0.9,
          eta: const Duration(minutes: 2),
        ),
      ];

      await open(tester);

      final tile = row('Dune (2021)');
      expect(texts(tile), ['Dune (2021)', 'Ready in 2 min']);
      expect(barOf(tester, tile), 0.9);
      await app.stop(tester);
    });

    testWidgets('draws the bar empty at nothing and full at everything', (
      tester,
    ) async {
      await start(tester);
      films.items = [
        entry(1, 'Empty', progress: 0),
        entry(2, 'Full', progress: 1, eta: null),
        entry(3, 'Half', progress: 0.5),
      ];

      await open(tester);

      expect(barOf(tester, row('Empty')), 0);
      expect(barOf(tester, row('Full')), 1);
      expect(barOf(tester, row('Half')), 0.5);
      await app.stop(tester);
    });

    testWidgets('draws a bar from sizes that are odd, never outside 0 to 1', (
      tester,
    ) async {
      await start(tester);
      QueueItem sized(int id, String title, num size, num left) => entry(
        id,
        title,
        progress: QueueItem.progressFrom(size: size, sizeLeft: left),
      );
      films.items = [
        sized(1, 'Over', 100, -50),
        sized(2, 'Under', 100, 150),
        sized(3, 'Empty', 0, 0),
        sized(4, 'Done', 100, 0),
        sized(5, 'Quarter', 100, 75),
      ];

      await open(tester);

      expect(barOf(tester, row('Over')), 1);
      expect(barOf(tester, row('Under')), 0);
      expect(barOf(tester, row('Empty')), 0);
      expect(barOf(tester, row('Done')), 1);
      expect(barOf(tester, row('Quarter')), 0.25);
      await app.stop(tester);
    });

    testWidgets('a release that waits has no bar and says so', (tester) async {
      await start(tester);
      films.items = [
        entry(1, 'Waiter', status: QueueStatus.delayed, eta: null),
        entry(2, 'Timed', status: QueueStatus.delayed),
      ];

      await open(tester);

      expect(texts(row('Waiter')), ['Waiter', 'Waiting for a release']);
      expect(texts(row('Timed')), [
        'Timed',
        'Waiting for a release, grabbed in 5 min',
      ]);
      expect(
        find.descendant(
          of: row('Waiter'),
          matching: find.byType(LinearProgressIndicator),
        ),
        findsNothing,
      );
      await app.stop(tester);
    });

    for (final (label, duration, line) in [
      ('seconds', const Duration(seconds: 30), 'Ready in under 1 min'),
      ('zero', Duration.zero, 'Ready in under 1 min'),
      ('59 seconds', const Duration(seconds: 59), 'Ready in under 1 min'),
      ('one minute', const Duration(seconds: 60), 'Ready in 1 min'),
      ('12 minutes', const Duration(minutes: 12), 'Ready in 12 min'),
      (
        'just under an hour',
        const Duration(minutes: 59, seconds: 59),
        'Ready in 59 min',
      ),
      ('one hour', const Duration(hours: 1), 'Ready in 1 h 0 min'),
      (
        'hours and minutes',
        const Duration(hours: 3, minutes: 7),
        'Ready in 3 h 7 min',
      ),
      ('a day', const Duration(hours: 25), 'Ready in 1 d 1 h'),
      ('59 minutes', const Duration(minutes: 59), 'Ready in 59 min'),
      ('60 minutes', const Duration(minutes: 60), 'Ready in 1 h 0 min'),
      ('23 hours', const Duration(hours: 23), 'Ready in 23 h 0 min'),
      ('24 hours', const Duration(hours: 24), 'Ready in 1 d 0 h'),
    ]) {
      testWidgets('says $label as "$line"', (tester) async {
        await start(tester);
        films.items = [entry(1, 'Timed', eta: duration)];

        await open(tester);

        expect(find.text(line), findsOneWidget);
        await app.stop(tester);
      });
    }

    for (final (label, item, line) in [
      ('no estimate', entry(1, 'Subject', eta: null), 'Downloading'),
      (
        'a finished transfer that still carries an estimate',
        entry(1, 'Subject', progress: 1),
        'Downloading',
      ),
      (
        'a transfer being imported that still carries an estimate',
        entry(1, 'Subject', trackedState: TrackedState.importing),
        'Importing',
      ),
      (
        'a paused transfer that still carries an estimate',
        entry(
          1,
          'Subject',
          status: QueueStatus.paused,
          eta: const Duration(minutes: 9),
        ),
        'Paused',
      ),
      ('paused', entry(1, 'Subject', status: QueueStatus.paused), 'Paused'),
      ('queued', entry(1, 'Subject', status: QueueStatus.queued), 'Queued'),
      (
        'downloaded and not yet imported',
        entry(
          1,
          'Subject',
          status: QueueStatus.completed,
          progress: 1,
          eta: null,
        ),
        'Downloaded',
      ),
      (
        'waiting to import',
        entry(
          1,
          'Subject',
          status: QueueStatus.completed,
          trackedState: TrackedState.importPending,
          progress: 1,
        ),
        'Waiting to import',
      ),
      (
        'importing',
        entry(
          1,
          'Subject',
          status: QueueStatus.completed,
          trackedState: TrackedState.importing,
          progress: 1,
        ),
        'Importing',
      ),
      (
        'imported',
        entry(
          1,
          'Subject',
          status: QueueStatus.completed,
          trackedState: TrackedState.imported,
          progress: 1,
        ),
        'Ready to watch',
      ),
      (
        'a stalled download with its reason',
        entry(
          1,
          'Subject',
          status: QueueStatus.warning,
          messages: ['The download is stalled with no connections'],
        ),
        'Needs a look: The download is stalled with no connections',
      ),
      (
        'a refused download',
        entry(1, 'Subject', status: QueueStatus.failed),
        'Needs a look: Failed',
      ),
      (
        'a download that will not import',
        entry(
          1,
          'Subject',
          trackedState: TrackedState.importBlocked,
          messages: ['No files found are eligible for import', 'Another'],
        ),
        'Needs a look: No files found are eligible for import',
      ),
      (
        'an unreachable client',
        entry(1, 'Subject', status: QueueStatus.downloadClientUnavailable),
        'Needs a look: Download client unavailable',
      ),
    ]) {
      testWidgets('says $label as "$line"', (tester) async {
        await start(tester);
        films.items = [item];

        await open(tester);

        expect(texts(row('Subject')), ['Subject', line]);
        await app.stop(tester);
      });
    }

    testWidgets('keeps the amber or red tone and an icon for what needs a '
        'look', (tester) async {
      await start(tester);
      films.items = [
        entry(1, 'Fine'),
        entry(
          2,
          'Stalled',
          status: QueueStatus.warning,
          messages: ['The download is stalled with no connections'],
        ),
        entry(3, 'Refused', status: QueueStatus.failed),
        entry(4, 'Odd', severity: QueueSeverity.warning),
      ];

      await open(tester);

      expect(texts(row('Odd')), ['Odd', 'Ready in 5 min']);
      expect(
        find.descendant(
          of: row('Odd'),
          matching: find.byIcon(Icons.download_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row('Odd'),
          matching: find.byIcon(Icons.warning_amber_outlined),
        ),
        findsNothing,
      );
      ItemState? stateOf(String title) => tester
          .widget<StateAccent>(
            find.ancestor(of: row(title), matching: find.byType(StateAccent)),
          )
          .state;
      expect(stateOf('Fine'), ItemState.downloading);
      expect(stateOf('Stalled'), ItemState.needsAttention);
      expect(stateOf('Refused'), ItemState.needsAttention);
      expect(
        find.descendant(
          of: row('Stalled'),
          matching: find.byIcon(Icons.warning_amber_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row('Refused'),
          matching: find.byIcon(Icons.error_outline),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row('Fine'),
          matching: find.byIcon(Icons.download_outlined),
        ),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('reads the percent to the floor, never a rounded up 100', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await start(tester);
      films.items = [entry(1, 'Almost', progress: 0.999)];

      await open(tester);

      expect(
        tester.getSemantics(find.text('Almost')).label,
        'Almost, 99 percent, Ready in 5 min',
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('is spoken as name, percent and the one line, in that order', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await start(tester);
      films.items = [
        entry(
          1,
          'Show.S02E05',
          episode: _episode(),
          progress: 0.4,
          eta: const Duration(minutes: 12),
        ),
        entry(2, 'Waiter', status: QueueStatus.delayed, eta: null),
        entry(
          3,
          'Stuck',
          status: QueueStatus.warning,
          progress: 0.1,
          messages: ['Stalled with no connections'],
        ),
      ];

      await open(tester);

      final spoken = tester.getSemantics(find.text('Show.S02E05'));
      expect(spoken, isSemantics(isButton: true));
      expect(spoken.label, 'Show.S02E05, S02E05, 40 percent, Ready in 12 min');
      expect(
        tester.getSemantics(find.text('Waiter')).label,
        'Waiter, Waiting for a release',
      );
      expect(
        tester.getSemantics(find.text('Stuck')).label,
        'Stuck, 10 percent, Needs a look: Stalled with no connections',
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('names a daily and an anime episode as before', (tester) async {
      await start(tester);
      films.items = [
        entry(
          1,
          'Daily',
          episode: QueueEpisode(
            seasonNumber: 31,
            episodeNumber: 136,
            seriesType: SeriesType.daily,
            airDay: DateTime.utc(2026, 12, 1),
          ),
        ),
        entry(
          2,
          'Anime',
          episode: const QueueEpisode(
            seasonNumber: 1,
            episodeNumber: 13,
            seriesType: SeriesType.anime,
            absoluteEpisodeNumber: 1,
          ),
        ),
      ];

      await open(tester);

      expect(texts(row('Daily'))[1], 'Tuesday, December 1, 2026 · S31E136');
      expect(texts(row('Anime'))[1], 'S01E13 · absolute 1');
      await app.stop(tester);
    });
  });

  group('the details of an entry', () {
    testWidgets('hold quality, client, service, protocol, indexer, languages '
        'and the figures the row leaves out', (tester) async {
      await start(tester, others: ['Shows']);
      films.items = [entry(1, 'A film')];
      module.of('Shows').items = [
        entry(
          1,
          'Show.S02E05',
          episode: _episode(),
          progress: 0.4,
          eta: const Duration(minutes: 12),
          details: QueueDetails(
            indexer: 'An Indexer',
            languages: const ['English', 'French'],
            customFormatScore: 10,
            added: DateTime.utc(2026, 12, 1, 9, 5),
            estimatedCompletion: DateTime.utc(2030, 1, 1, 10, 5),
          ),
        ),
      ];
      await open(tester);

      await tester.tap(find.text('Show.S02E05'));
      await step(tester);

      for (final text in [
        'Show.S02E05',
        'S02E05',
        'Downloading',
        '40% · 1.5 GiB left',
        '12 min remaining',
        'WEBDL-1080p',
        'Torrents',
        'Shows',
        'Torrent',
        'An Indexer',
        'English, French',
        '10',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Added'), findsOneWidget);
      expect(find.text('Expected to finish'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('give every reason of a flagged entry in full', (tester) async {
      await start(tester);
      films.items = [
        entry(
          1,
          'Flagged',
          status: QueueStatus.warning,
          messages: ['The first reason', 'The second reason'],
        ),
      ];
      await open(tester);

      expect(texts(row('Flagged')), [
        'Flagged',
        'Needs a look: The first reason',
      ]);
      await tester.tap(find.text('Flagged'));
      await step(tester);

      expect(find.text('The first reason'), findsOneWidget);
      expect(find.text('The second reason'), findsOneWidget);
      expect(find.text('Warning · Download client warning'), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('the head of the list', () {
    testWidgets('is one More menu while nothing needs a look', (tester) async {
      await start(tester);
      films.items = [entry(1, 'Fine')];

      await open(tester);

      expect(moreButton, findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);
      await app.stop(tester);
    });

    testWidgets('adds the Needs a look chip only when something does', (
      tester,
    ) async {
      await start(tester);
      films.items = [
        entry(1, 'Fine'),
        entry(2, 'Refused', status: QueueStatus.failed),
      ];

      await open(tester);

      expect(
        find.widgetWithText(FilterChip, 'Needs a look: 1'),
        findsOneWidget,
      );
      expect(moreButton, findsOneWidget);
      expect(find.byType(OutlinedButton), findsOneWidget);

      films.items = [entry(1, 'Fine')];
      await tester.pump(_interval);
      await step(tester);

      expect(find.byType(FilterChip), findsNothing);
      expect(moreButton, findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('holds sort, filters, select and refresh and nothing else', (
      tester,
    ) async {
      await start(tester);
      films.items = [entry(1, 'Fine')];
      await open(tester);

      await tester.tap(moreButton);
      await step(tester);

      expect(find.byType(MenuItemButton), findsNWidgets(3));
      expect(find.byType(SubmenuButton), findsOneWidget);
      expect(find.textContaining('Sort:'), findsOneWidget);
      expect(find.textContaining('Filters:'), findsOneWidget);
      expect(find.text('Select'), findsOneWidget);
      expect(find.text('Refresh the queue'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('has no menu for a queue that is empty, failed or loading', (
      tester,
    ) async {
      await start(tester);
      await open(tester);
      expect(find.text('Nothing is downloading.'), findsOneWidget);
      expect(moreButton, findsNothing);
      await app.stop(tester);
    });

    testWidgets('has no menu while the first read is under way', (
      tester,
    ) async {
      useScreen(tester);
      module = QueueModule();
      films = module.of('Films')..readGate = Completer();
      app = await TestApp.start(tester, modules: [module]);
      await app.add(module, 'Films');
      await app.pump(tester);
      await go(tester, 'Activity');

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(moreButton, findsNothing);

      films
        ..items = [entry(1, 'Fine')]
        ..readGate!.complete();
      await step(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(moreButton, findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('has no menu or row for an instance that cannot be read', (
      tester,
    ) async {
      await start(tester);
      films.failure = const Unreachable();

      await open(tester);

      expect(find.textContaining('did not answer'), findsOneWidget);
      expect(moreButton, findsNothing);
      expect(find.byType(ListTile), findsNothing);
      await app.stop(tester);
    });

    testWidgets('keeps the rows and the menu when a later read fails', (
      tester,
    ) async {
      await start(tester);
      films.items = [entry(1, 'Fine')];
      await open(tester);

      films.failure = const ServerError(statusCode: 500);
      await tester.pump(_interval);
      await step(tester);

      expect(texts(row('Fine')), ['Fine', 'Ready in 5 min']);
      expect(find.textContaining('Saved data from'), findsOneWidget);
      expect(moreButton, findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('selecting replaces the menu with the selection bar and back '
        'brings it', (tester) async {
      await start(tester);
      films.items = [entry(1, 'Fine')];
      await open(tester);

      await chooseFromMore(tester, 'Select');

      expect(moreButton, findsNothing);
      expect(find.text('0 selected'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await step(tester);
      expect(moreButton, findsOneWidget);
      await app.stop(tester);
    });
  });

  group('large text', () {
    for (final (name, dark, trueBlack) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fits 320 dp at $scale x text in $name', (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final semantics = tester.ensureSemantics();
          await start(tester, size: const Size(320, 4000));
          if (dark) {
            await app.services.preferences.setThemeMode(AppThemeMode.dark);
            await app.services.preferences.setTrueBlack(trueBlack);
          }
          films.items = [
            entry(
              1,
              'A.Very.Long.Release.Name.Of.A.Show.S02E05.2160p.UHD.BluRay-GRP',
              episode: _episode(),
              eta: const Duration(hours: 3, minutes: 7),
            ),
            entry(
              2,
              'Dune.2021.1080p',
              movie: const QueueMovie(
                title: 'A very long title of a movie with a long second part',
                year: 2021,
              ),
            ),
            entry(
              3,
              'Stalled',
              status: QueueStatus.warning,
              messages: [
                'The download is stalled with no connections and has been '
                    'for a very long time indeed',
              ],
            ),
            entry(4, 'Waiting', status: QueueStatus.delayed),
          ];

          await open(tester);

          expect(tester.takeException(), isNull);
          final inRows = written(find.byType(ListTile));
          expect(inRows, findsNWidgets(9));
          expectTextFits(inRows);
          final movieTitle = find.text(
            'A very long title of a movie with a long second part (2021)',
          );
          final movie = tester.widget<Text>(movieTitle);
          expect(movie.maxLines, 3);
          expect(movie.overflow, TextOverflow.ellipsis);
          if (scale == 1.0) {
            expect(
              tester.renderObject<RenderParagraph>(movieTitle).size.height,
              greaterThan(0),
            );
            expect(
              tester
                  .renderObject<RenderParagraph>(find.text('Waiting'))
                  .didExceedMaxLines,
              isFalse,
            );
            expect(
              tester
                  .renderObject<RenderParagraph>(find.text('Stalled'))
                  .didExceedMaxLines,
              isFalse,
            );
          }
          final release = tester.widget<Text>(
            find.text(
              'A.Very.Long.Release.Name.Of.A.Show.S02E05.2160p.UHD.BluRay-GRP',
            ),
          );
          expect(release.overflow, TextOverflow.ellipsis);
          expect(release.maxLines, 3);
          await tester.tap(moreButton);
          await step(tester);
          expectTextFits(find.textContaining('Sort:'));
          expectTextFits(find.textContaining('Filters:'));
          expect(tester.takeException(), isNull);
          semantics.dispose();
          await app.stop(tester);
        });
      }
    }
  });

  group('artwork', () {
    final poster = [
      MediaImage(
        type: MediaImageType.poster,
        remoteUrl: Uri.parse('https://images.invalid/poster.jpg'),
      ),
    ];

    Future<void> openWith(
      WidgetTester tester,
      ArtworkSpy spy, {
      required bool artwork,
    }) async {
      useScreen(tester);
      module = QueueModule();
      films = module.of('Films');
      app = await TestApp.start(tester, modules: [module]);
      await app.add(module, 'Films');
      films.items = [
        entry(1, 'Show.S02E05', episode: _episode(images: poster)),
        entry(
          2,
          'Dune.2021',
          movie: QueueMovie(title: 'Dune', images: poster),
        ),
      ];
      if (!artwork) {
        await app.services.preferences.setLoadThirdPartyArtwork(false);
      }
      final router = createRouter(app.services.modules);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appServicesProvider.overrideWithValue(app.services),
            spy.override,
          ],
          retry: (_, _) => null,
          child: MaterialApp.router(
            theme: ArrTheme.light(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await settle(tester);
      await tester.pumpAndSettle();
      router.go('/activity');
      await step(tester);
    }

    testWidgets('off, no image is asked for, built or fetched', (tester) async {
      final counting = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counting;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();

      await openWith(tester, spy, artwork: false);

      expect(find.text('Show.S02E05'), findsOneWidget);
      expect(spy.served, isEmpty);
      expect(counting.clients, 0);
      expect(_imagesIn(tester), isEmpty);
      expect(find.byType(ArtworkPlaceholder), findsWidgets);
      await app.stop(tester);
    });

    testWidgets('on, the poster of each row is asked for', (tester) async {
      final spy = ArtworkSpy();

      await openWith(tester, spy, artwork: true);

      expect(
        spy.served,
        contains(Uri.parse('https://images.invalid/poster.jpg')),
      );
      expect(_imagesIn(tester), isNotEmpty);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 11));
      await app.stop(tester);
    });
  });
}
