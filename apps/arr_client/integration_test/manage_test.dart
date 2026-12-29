library;

import 'package:arr_client/features/library/library_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:sonarr/sonarr_module.dart';
import 'package:ui/ui.dart';

import 'support/asked.dart';
import 'support/fake_manage.dart';
import 'support/fake_server.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';

const films = 'Films';
const shows = 'Shows';

const movieTitles = ['Amber Road', 'Birch Road', 'Cobalt Road', 'Dune Road'];
const seriesTitles = [
  'Elm Street',
  'Flint Street',
  'Grove Street',
  'Heron Street',
];

late RadarrLocalizations radarr;
late SonarrLocalizations sonarr;
final shared = lookupUiLocalizations(const Locale('en'));

void main() {
  setUpAll(() async {
    radarr = await RadarrLocalizations.delegate.load(const Locale('en'));
    sonarr = await SonarrLocalizations.delegate.load(const Locale('en'));
  });

  manageTest(
    'turns monitoring of a movie, series, season and episode off and on, '
    'and back when the server refuses',
    (app, servers) async {
      final (:radarrFake, :sonarrFake, :radarrServer, :sonarrServer) = servers;

      Future<void> toggle(
        FakeManaged fake,
        FakeServer server, {
        required String line,
        required Map<String, Object?> Function(bool monitored) body,
        required Object? Function() has,
      }) async {
        for (final to in [false, true]) {
          await app.waitUntil(
            () => app.monitored == !to,
            reason: 'monitoring ${!to}',
          );
          final expected = body(to);
          await app.tap(find.byType(SwitchListTile).first);
          await app.expectWrite(fake, line, body: expected);
          expect(has(), to, reason: line);
          await app.waitUntil(
            () => app.monitored == to,
            reason: 'monitoring $to',
          );
        }

        fake.refuseNext = 'Not allowed here';
        final expected = body(false);
        final sent = fake.writes.length;
        final answer = server.hold();
        await app.tap(find.byType(SwitchListTile).first);
        expect(app.monitored, isFalse, reason: 'shown at once');
        answer.complete();
        await app.waitUntil(() => fake.writes.length > sent, reason: line);
        await app.expectWrite(fake, line, body: expected);
        expect(has(), isTrue, reason: 'the server kept it');
        await app.waitFor(find.textContaining('Not allowed here'));
        await app.waitUntil(() => app.monitored, reason: 'monitoring back on');
        await app.tap(find.byTooltip('Close'));
        await app.waitUntilGone(find.textContaining('Not allowed here'));
        app.expectNoMoreWrites(fake);
      }

      Map<String, Object?> record(FakeManaged fake, bool monitored) => {
        ...fake.served(1),
        'monitored': monitored,
      };

      await app.openMovie(movieTitles[0]);
      await toggle(
        radarrFake,
        radarrServer,
        line: 'PUT movie/1',
        body: (to) => record(radarrFake, to),
        has: () => radarrFake.item(1)['monitored'],
      );
      await app.back();

      await app.openSeries(seriesTitles[0]);
      await toggle(
        sonarrFake,
        sonarrServer,
        line: 'PUT series/1',
        body: (to) => record(sonarrFake, to),
        has: () => sonarrFake.item(1)['monitored'],
      );

      await app.openSeason(1);
      Map<String, Object?> season() => (sonarrFake.item(1)['seasons']! as List)
          .cast<Map<String, Object?>>()
          .first;
      await toggle(
        sonarrFake,
        sonarrServer,
        line: 'PUT series/1',
        body: (to) {
          final series = copyOf(sonarrFake.item(1));
          (series['seasons']! as List)
                  .cast<Map<String, Object?>>()
                  .first['monitored'] =
              to;
          return series;
        },
        has: () => season()['monitored'],
      );

      await app.openEpisode('Pilot');
      await toggle(
        sonarrFake,
        sonarrServer,
        line: 'PUT episode/monitor',
        body: (to) => {
          'episodeIds': [101],
          'monitored': to,
        },
        has: () => sonarrFake.episode(101)['monitored'],
      );
      expect(radarrFake.writes, hasLength(3));
    },
  );

  manageTest('searches, refreshes and rescans where the server offers it, and '
      'shows how each task goes', (app, servers) async {
    final (:radarrFake, :sonarrFake, radarrServer: _, sonarrServer: _) =
        servers;

    Future<void> run(
      FakeManaged fake, {
      required String task,
      required String started,
      required Future<void> Function() start,
      required Map<String, Object?> body,
      Map<String, Object?> end = const {
        'status': 'completed',
        'result': 'successful',
      },
    }) async {
      fake.task = {'status': 'started'};
      await app.waitUntilGone(find.text(started));
      await start();
      await app.waitFor(find.text(started));
      await app.expectWrite(fake, 'POST command', body: body);
      await app.waitFor(find.text(shared.taskRunning(task)));
      fake.task = end;
      await app.waitFor(
        find.text(
          end['result'] == 'successful'
              ? shared.taskSucceeded(task)
              : shared.taskFailed(task),
        ),
      );
      await app.waitUntilGone(find.text(shared.taskRunning(task)));
    }

    Future<void> search(
      FakeManaged fake,
      String label,
      Map<String, Object?> body, {
      Map<String, Object?>? end,
    }) => run(
      fake,
      task: shared.taskSearch,
      started: shared.searchStarted,
      start: () => app.tap(app.button(label)),
      body: body,
      end: end ?? const {'status': 'completed', 'result': 'successful'},
    );

    Future<void> fromMenu(
      FakeManaged fake, {
      required String more,
      required String refresh,
      required String rescan,
      required Map<String, Object?> refreshBody,
      required Map<String, Object?> rescanBody,
    }) async {
      await run(
        fake,
        task: shared.taskRefresh,
        started: shared.refreshStarted,
        start: () async {
          await app.tap(find.byTooltip(more));
          await app.tap(find.text(refresh));
        },
        body: refreshBody,
      );
      await run(
        fake,
        task: shared.taskRescan,
        started: shared.rescanStarted,
        start: () async {
          await app.tap(find.byTooltip(more));
          await app.tap(find.text(rescan));
        },
        body: rescanBody,
      );
    }

    await app.openMovie(movieTitles[0]);
    await search(radarrFake, radarr.movieAutomaticSearch, {
      'name': 'MoviesSearch',
      'movieIds': [1],
    });
    await fromMenu(
      radarrFake,
      more: radarr.movieMoreActions,
      refresh: radarr.movieRefreshMetadata,
      rescan: radarr.movieRescanFiles,
      refreshBody: {
        'name': 'RefreshMovie',
        'movieIds': [1],
      },
      rescanBody: {'name': 'RescanMovie', 'movieId': 1},
    );
    await search(
      radarrFake,
      radarr.movieAutomaticSearch,
      {
        'name': 'MoviesSearch',
        'movieIds': [1],
      },
      end: {
        'status': 'completed',
        'result': 'unsuccessful',
        'message': 'No indexer is left',
      },
    );
    expect(find.text('No indexer is left'), findsOneWidget);

    radarrFake.refuseNext = 'Searching is off';
    await app.tap(app.button(radarr.movieAutomaticSearch));
    await app.expectWrite(
      radarrFake,
      'POST command',
      body: {
        'name': 'MoviesSearch',
        'movieIds': [1],
      },
    );
    await app.waitFor(find.textContaining('Searching is off'));
    expect(find.text(shared.searchStarted), findsNothing);
    await app.tap(find.byTooltip('Close'));
    await app.waitUntilGone(find.textContaining('Searching is off'));
    await app.back();

    await app.openSeries(seriesTitles[0]);
    await search(sonarrFake, sonarr.automaticSearch, {
      'name': 'SeriesSearch',
      'seriesId': 1,
    });
    await fromMenu(
      sonarrFake,
      more: sonarr.moreActions,
      refresh: sonarr.refreshMetadata,
      rescan: sonarr.rescanFiles,
      refreshBody: {
        'name': 'RefreshSeries',
        'seriesIds': [1],
      },
      rescanBody: {'name': 'RescanSeries', 'seriesId': 1},
    );

    await app.openSeason(1);
    expect(find.byTooltip(sonarr.moreActions), findsNothing);
    await search(sonarrFake, sonarr.automaticSearch, {
      'name': 'SeasonSearch',
      'seriesId': 1,
      'seasonNumber': 1,
    });
    await app.openEpisode('Pilot');
    expect(find.byTooltip(sonarr.moreActions), findsNothing);
    await search(sonarrFake, sonarr.automaticSearch, {
      'name': 'EpisodeSearch',
      'episodeIds': [101],
    });

    app
      ..expectNoMoreWrites(radarrFake)
      ..expectNoMoreWrites(sonarrFake);
  });

  manageTest(
    'lists the releases of a movie, season and episode with what is known '
    'of them, sorted and filtered',
    (app, servers) async {
      final (:radarrFake, :sonarrFake, radarrServer: _, sonarrServer: _) =
          servers;
      await app.openMovie(movieTitles[0]);
      await app.tap(app.button(radarr.movieInteractiveSearch));
      await app.waitForReleases(_all);
      expect(radarrFake.searches, [
        {'movieId': '1'},
      ]);

      Future<void> expectFacts(
        String title,
        List<String> facts, {
        List<Pattern> without = const [],
      }) async {
        final row = releaseRow(title);
        await app.reveal(row);
        for (final fact in facts) {
          expect(within(row, find.text(fact)), findsOneWidget, reason: fact);
        }
        expect(within(row, find.textContaining('Age: ')), findsOneWidget);
        for (final absent in without) {
          expect(within(row, find.textContaining(absent)), findsNothing);
        }
      }

      await expectFacts(
        'Alpha.Release',
        [
          shared.releaseIndexer('Fake Indexer'),
          shared.releaseTorrent,
          shared.releaseSize('476.8 MiB'),
          shared.releaseQuality('HD-1080p'),
          shared.releaseLanguages('English'),
          shared.releaseSeeders(12),
          shared.releaseLeechers(3),
          shared.releaseScore(10),
        ],
        without: [shared.releaseRejected],
      );
      await expectFacts(
        'Bravo.Release',
        [
          shared.releaseIndexer('Other Indexer'),
          shared.releaseUsenet,
          shared.releaseSize('858.3 MiB'),
          shared.releaseQuality('UHD-2160p'),
          shared.releaseLanguages('German'),
          shared.releaseScore(50),
          shared.releaseRejected,
          'Not enough free space',
          'Quality is not wanted',
        ],
        without: ['Seeders', 'Leechers'],
      );
      await expectFacts('Charlie.Release', [
        shared.releaseSize('95.4 MiB'),
        shared.releaseSeeders(40),
        shared.releaseLeechers(0),
        shared.releaseScore(-5),
        shared.releaseUnmatched,
      ]);
      await app.reveal(find.byTooltip(shared.releaseSortTooltip), up: true);

      Future<void> sortBy(String entry, List<String> order) async {
        await app.tap(find.byTooltip(shared.releaseSortTooltip));
        await app.tap(
          find.ancestor(
            of: find.text(entry),
            matching: find.byWidgetPredicate(
              (widget) => widget is CheckedPopupMenuItem,
            ),
          ),
        );
        await app.waitForReleases(order);
      }

      await sortBy(shared.releaseSortScore, ['Bravo', 'Alpha', 'Charlie']);
      await sortBy(shared.releaseSortAscending, ['Charlie', 'Alpha', 'Bravo']);
      await sortBy(shared.releaseSortSeeders, ['Charlie', 'Alpha', 'Bravo']);
      await sortBy(shared.releaseSortAscending, ['Alpha', 'Charlie', 'Bravo']);
      await sortBy(shared.releaseSortSize, ['Bravo', 'Alpha', 'Charlie']);
      await sortBy(shared.releaseSortAge, ['Charlie', 'Alpha', 'Bravo']);
      await sortBy(shared.releaseSortDescending, ['Bravo', 'Alpha', 'Charlie']);
      await sortBy(shared.releaseSortTitle, _all);
      await sortBy(shared.releaseSortDescending, ['Charlie', 'Bravo', 'Alpha']);
      await sortBy(shared.releaseSortServer, _all);

      for (final (text, shown) in [
        ('bravo', ['Bravo']),
        ('fake indexer', ['Alpha', 'Charlie']),
      ]) {
        await app.enterInto(find.byType(TextField), text);
        await app.waitForReleases(shown);
        await app.waitFor(find.text(strings.releasesCount(shown.length, 3)));
      }
      await app.enterInto(find.byType(TextField), '');
      await app.waitForReleases(_all);

      Future<void> filter(Finder choice, List<String> shown) async {
        await app.tap(find.byIcon(Icons.filter_list));
        await app.tap(choice);
        await app.tap(app.button(strings.releasesShowResults(shown.length)));
        await app.waitForReleases(shown);
        await app.tap(find.byIcon(Icons.filter_list));
        await app.tap(app.button(strings.libraryClearFilters));
        await app.tap(app.button(strings.releasesShowResults(3)));
        await app.waitForReleases(_all);
      }

      Finder chip(String label) => find.widgetWithText(FilterChip, label);
      await filter(
        find.widgetWithText(SwitchListTile, strings.releasesFilterHideRejected),
        ['Alpha'],
      );
      await filter(chip(strings.queueUsenet), ['Bravo']);
      await filter(chip(strings.queueTorrent), ['Alpha', 'Charlie']);
      await filter(chip('Other Indexer'), ['Bravo']);
      await filter(chip('UHD-2160p'), ['Bravo']);
      await filter(chip('English'), ['Alpha', 'Charlie']);
      expect(radarrFake.searches, hasLength(1));
      await app.back();
      await app.back();

      await app.openSeries(seriesTitles[0]);
      expect(app.button(sonarr.interactiveSearch), findsNothing);
      await app.openSeason(1);
      await app.tap(app.button(sonarr.interactiveSearch));
      await app.waitForReleases(_all);
      expect(sonarrFake.searches.last, {'seriesId': '1', 'seasonNumber': '1'});
      await app.back();
      await app.openEpisode('Pilot');
      await app.tap(app.button(sonarr.interactiveSearch));
      await app.waitForReleases(_all);
      expect(sonarrFake.searches.last, {'episodeId': '101'});
      expect(sonarrFake.searches, hasLength(2));
      expect(radarrFake.writes, isEmpty);
      expect(sonarrFake.writes, isEmpty);
    },
  );

  manageTest(
    'grabs a rejected release only after repeating why and being told to, '
    'and one without reasons at once',
    (app, servers) async {
      final (:radarrFake, :sonarrFake, radarrServer: _, sonarrServer: _) =
          servers;

      Future<void> grabEach(FakeManaged fake, Map<String, int> target) async {
        await app.waitForReleases(_all);

        await app.grab('Alpha.Release');
        await app.expectWrite(
          fake,
          'POST release',
          body: {'guid': 'alpha', 'indexerId': 1},
        );
        expect(find.byType(AlertDialog), findsNothing);

        final dialog = find.byType(AlertDialog);
        Future<void> ask() async {
          await app.grab('Bravo.Release');
          await app.waitFor(
            within(dialog, find.text(strings.releaseConfirmRejectedTitle)),
          );
          for (final text in [
            'Bravo.Release',
            'Not enough free space',
            'Quality is not wanted',
          ]) {
            expect(
              within(dialog, find.textContaining(text)),
              findsOneWidget,
              reason: text,
            );
          }
        }

        await ask();
        app.expectNoMoreWrites(fake);
        await app.tap(within(dialog, app.button(shared.cancel)));
        await app.waitUntilGone(dialog);
        await ask();
        app.expectNoMoreWrites(fake);
        await app.confirm(strings.releaseConfirmButton);
        await app.expectWrite(
          fake,
          'POST release',
          body: {'guid': 'bravo', 'indexerId': 2},
        );

        await app.grab('Charlie.Release');
        await app.waitFor(
          within(dialog, find.textContaining(strings.releaseConfirmUnmatched)),
        );
        app.expectNoMoreWrites(fake);
        await app.confirm(strings.releaseConfirmButton);
        await app.expectWrite(
          fake,
          'POST release',
          body: {'guid': 'charlie', 'indexerId': 1, ...target},
        );
        await app.waitUntil(
          () => find.text(shared.releaseGrabSent).evaluate().isNotEmpty,
          reason: 'the grab marked',
        );
        app.expectNoMoreWrites(fake);
        await app.back();
      }

      await app.openMovie(movieTitles[0]);
      await app.tap(app.button(radarr.movieInteractiveSearch));
      await grabEach(radarrFake, {'movieId': 1});
      await app.back();

      await app.openSeries(seriesTitles[0]);
      await app.openSeason(1);
      await app.tap(app.button(sonarr.interactiveSearch));
      await grabEach(sonarrFake, {'seriesId': 1, 'seasonNumber': 1});
      await app.openEpisode('Pilot');
      await app.tap(app.button(sonarr.interactiveSearch));
      await grabEach(sonarrFake, {'episodeId': 101});
      expect(radarrFake.writes, hasLength(3));
      expect(sonarrFake.writes, hasLength(6));
    },
  );

  manageTest(
    'saves only what was changed of a movie and series, on top of what '
    'the server has by then, and applies a monitoring option',
    (app, servers) async {
      final (:radarrFake, :sonarrFake, radarrServer: _, sonarrServer: _) =
          servers;

      Future<void> openEdit(String more, String edit, String name) async {
        await app.tap(find.byTooltip(more));
        await app.tap(find.text(edit));
        await app.waitFor(find.text(strings.editTitle(name)));
        await app.waitFor(find.widgetWithText(FilterChip, 'kids'));
      }

      Future<void> save(
        FakeManaged fake,
        String line,
        Map<String, Object?> changes,
      ) async {
        final expected = {...fake.served(1), ...changes};
        await app.tap(app.button(strings.editSave));
        final sent = await app.expectWrite(fake, line);
        expect(sent.body, expected);
        await app.waitUntilGone(find.byType(BottomSheet));
      }

      Finder chip(String label) => find.widgetWithText(FilterChip, label);

      final movie = '${movieTitles[0]} (2001)';
      await app.openMovie(movieTitles[0]);
      Future<void> editMovie() =>
          openEdit(radarr.movieMoreActions, radarr.movieEdit, movie);
      await editMovie();
      await app.choose(strings.addQualityProfile, 'Ultra');
      await app.choose(strings.addMinimumAvailability, strings.addInCinemas);
      await app.tap(chip('kids'));
      await save(radarrFake, 'PUT movie/1', {
        'qualityProfileId': 2,
        'minimumAvailability': 'inCinemas',
        'tags': [3, 4],
      });
      await app.reveal(find.text('Ultra'));

      await editMovie();
      radarrFake.item(1)
        ..['qualityProfileId'] = 1
        ..['monitored'] = false
        ..['overview'] = 'Rewritten elsewhere.'
        ..['serverNote'] = 'changed elsewhere';
      await app.tap(chip('family'));
      await save(radarrFake, 'PUT movie/1', {
        'tags': [4],
      });
      await app.reveal(find.text('HD'));
      await app.reveal(find.text('Rewritten elsewhere.'), up: true);
      await app.reveal(find.byType(SwitchListTile), up: true);
      await app.waitUntil(
        () => !app.monitored,
        reason: 'monitoring as changed',
      );

      for (final monitored in [true, false]) {
        await editMovie();
        await app.tap(
          within(
            find.byType(BottomSheet),
            find.widgetWithText(SwitchListTile, strings.editMonitored),
          ),
        );
        await save(radarrFake, 'PUT movie/1', {'monitored': monitored});
        await app.waitUntil(
          () => app.monitored == monitored,
          reason: 'monitoring $monitored',
        );
      }
      await app.back();

      final series = '${seriesTitles[0]} (2001)';
      await app.openSeries(seriesTitles[0]);
      Future<void> editSeries() =>
          openEdit(sonarr.moreActions, sonarr.editSeries, series);
      final folders = find.widgetWithText(
        SwitchListTile,
        strings.addSeasonFolders,
      );
      Future<void> showDetails() async {
        final toggle = find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              (widget.data == sonarr.showMoreDetails ||
                  widget.data == sonarr.showFewerDetails),
        );
        await app.reveal(find.byTooltip(sonarr.moreActions), up: true);
        await app.reveal(toggle);
        final more = find.text(sonarr.showMoreDetails);
        if (more.evaluate().isEmpty) return;
        await app.tap(more);
      }

      await editSeries();
      await app.choose(strings.addQualityProfile, 'Ultra');
      await app.choose(strings.addSeriesType, strings.addSeriesTypeAnime);
      await app.tap(folders);
      await app.tap(chip('kids'));
      await save(sonarrFake, 'PUT series/1', {
        'qualityProfileId': 2,
        'seriesType': 'anime',
        'seasonFolder': false,
        'tags': [3, 4],
      });
      await showDetails();
      await app.reveal(find.text(sonarr.typeAnime));

      await editSeries();
      sonarrFake.item(1)
        ..['qualityProfileId'] = 1
        ..['overview'] = 'Rewritten elsewhere.'
        ..['serverNote'] = 'changed elsewhere';
      await app.choose(strings.addSeriesType, strings.addSeriesTypeDaily);
      await app.tap(folders);
      await save(sonarrFake, 'PUT series/1', {
        'seriesType': 'daily',
        'seasonFolder': true,
      });
      await showDetails();
      await app.reveal(find.text(sonarr.typeDaily));
      await app.reveal(find.text('Rewritten elsewhere.'), up: true);

      await editSeries();
      for (final (label, option) in [
        (sonarr.monitorMissing, 'missing'),
        (sonarr.monitorNone, 'none'),
      ]) {
        await app.choose(strings.editMonitorOption, label);
        await app.tap(app.button(strings.editApplyMonitorOption));
        await app.expectWrite(
          sonarrFake,
          'POST seasonpass',
          body: {
            'series': [
              {'id': 1},
            ],
            'monitoringOptions': {'monitor': option},
          },
        );
        await app.waitFor(find.text(strings.editMonitorOptionAccepted(shows)));
      }
      app
        ..expectNoMoreWrites(radarrFake)
        ..expectNoMoreWrites(sonarrFake);
    },
  );

  manageTest(
    'deletes a file, and movies and series with each choice of files and '
    'import list exclusion, after naming what goes',
    (app, servers) async {
      final (:radarrFake, :sonarrFake, radarrServer: _, sonarrServer: _) =
          servers;
      final dialog = find.byType(AlertDialog);

      Future<void> deleteFile(
        FakeManaged fake,
        String label,
        String line,
      ) async {
        final path = fake.filePath;
        Future<void> ask() async {
          await app.reveal(find.text(label));
          await app.tap(find.text(label));
          await app.waitFor(within(dialog, find.text(path)));
        }

        await ask();
        await app.tap(within(dialog, app.button(shared.cancel)));
        await app.waitUntilGone(dialog);
        await ask();
        app.expectNoMoreWrites(fake);
        await app.confirm(label);
        final sent = await app.expectWrite(fake, line);
        expect(sent.query, isEmpty);
        await app.waitUntilGone(find.text(label));
      }

      await app.openMovie(movieTitles[0]);
      await deleteFile(
        radarrFake,
        radarr.movieDeleteFile,
        'DELETE moviefile/11',
      );
      await app.reveal(find.text(radarr.movieNoFile));
      await app.back();
      await app.openSeries(seriesTitles[0]);
      await app.openSeason(1);
      await app.openEpisode('Pilot');
      await deleteFile(sonarrFake, sonarr.deleteFile, 'DELETE episodefile/21');
      await app.reveal(find.text(sonarr.noFile));
      await app.back();
      await app.back();
      await app.back();

      bool chosen(String label) => app.tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, label),
          )
          .value!;

      const choices = [
        (false, false),
        (true, false),
        (false, true),
        (true, true),
      ];
      for (final series in [false, true]) {
        final fake = series ? sonarrFake : radarrFake;
        final kind = series ? 'series' : 'movie';
        final titles = series ? seriesTitles : movieTitles;
        final service = series ? shows : films;
        for (final (index, (files, exclude)) in choices.indexed) {
          final title = titles[index];
          final id = index + 1;
          series ? await app.openSeries(title) : await app.openMovie(title);
          Future<void> openDelete() async {
            await app.tap(
              find.byTooltip(
                series ? sonarr.moreActions : radarr.movieMoreActions,
              ),
            );
            await app.tap(
              find.text(series ? sonarr.deleteSeries : radarr.movieDelete),
            );
            await app.waitFor(
              find.widgetWithText(CheckboxListTile, strings.deleteFiles),
            );
            expect(
              within(dialog, find.text('$title (${2000 + id})')),
              findsOneWidget,
            );
            expect(
              within(dialog, find.text(strings.itemOnService(service))),
              findsOneWidget,
            );
            expect(within(dialog, find.byType(EditableText)), findsNothing);
            expect(chosen(strings.deleteFiles), isFalse);
            expect(chosen(strings.deleteExclude), isFalse);
          }

          Future<void> set(String label, {required bool to}) async {
            if (chosen(label) != to) await app.tap(find.text(label));
            expect(chosen(label), to, reason: label);
          }

          if (index == 0) {
            await openDelete();
            await set(strings.deleteFiles, to: true);
            await set(strings.deleteExclude, to: true);
            await app.tap(within(dialog, app.button(shared.cancel)));
            await app.waitUntilGone(dialog);
          }
          await openDelete();
          if (index == 0) {
            for (final label in [strings.deleteFiles, strings.deleteExclude]) {
              await set(label, to: true);
              await set(label, to: false);
            }
          }
          await set(strings.deleteFiles, to: files);
          await set(strings.deleteExclude, to: exclude);
          app.expectNoMoreWrites(fake);
          await app.confirm(strings.deleteConfirm(kind));
          final sent = await app.expectWrite(fake, 'DELETE $kind/$id');
          expect(sent.query, {
            'deleteFiles': '$files',
            series ? 'addImportListExclusion' : 'addImportExclusion':
                '$exclude',
          });
          await app.waitUntilGone(app.libraryTile(title));
        }
        expect(fake.items, isEmpty);
        app.expectNoMoreWrites(fake);
      }
    },
  );

  manageTest(
    'changes monitoring, quality profile and tags of several movies and '
    'series at once, listing what failed, and searches them',
    (app, servers) async {
      final (:radarrFake, :sonarrFake, :radarrServer, :sonarrServer) = servers;
      await app.goTo(strings.navLibrary);

      for (final series in [false, true]) {
        final fake = series ? sonarrFake : radarrFake;
        final server = series ? sonarrServer : radarrServer;
        final titles = (series ? seriesTitles : movieTitles).take(2).toList();
        final names = [
          for (final (index, title) in titles.indexed)
            '$title (${2001 + index})',
        ];
        final service = series ? shows : films;
        final items = series ? 'series' : 'movie';
        final ids = series ? 'seriesIds' : 'movieIds';
        await app.openTab(series ? strings.tabSeries : strings.tabMovies);

        Future<void> select() async {
          await app.tap(find.byTooltip(strings.selectionStart));
          for (final title in titles) {
            await app.tap(app.libraryTile(title));
          }
          await app.waitFor(find.text(strings.selectionCount(2)));
        }

        Future<void> edit({
          String? monitoring,
          String? quality,
          String? tagChange,
          List<String> tags = const [],
        }) async {
          await app.tap(app.button(strings.selectionEdit));
          if (monitoring != null) {
            await app.choose(strings.libraryFilterMonitoring, monitoring);
          }
          if (quality != null) {
            await app.choose(strings.addQualityProfile, quality);
          }
          if (tagChange != null) {
            await app.choose(strings.addTags, tagChange);
            for (final tag in tags) {
              await app.tap(find.widgetWithText(FilterChip, tag));
            }
          }
          await app.tap(app.button(strings.bulkReview));
          for (final title in names) {
            await app.waitFor(
              within(find.byType(AlertDialog), find.textContaining(title)),
            );
          }
          app.expectNoMoreWrites(fake);
          await app.confirm(strings.bulkConfirm(2));
        }

        Future<void> expectEdit(Map<String, Object?> changes) async {
          final sent = await app.expectWrite(fake, 'PUT $items/editor');
          expect(sent.body, {
            ids: unorderedEquals([1, 2]),
            ...changes,
          });
        }

        void expectBoth(String field, Object? value) {
          for (final id in [1, 2]) {
            expect(fake.item(id)[field], value, reason: '$items $id: $field');
          }
        }

        await select();
        fake.refuseNext = 'Nothing may change now';
        await edit(monitoring: strings.bulkUnmonitor);
        await expectEdit({'monitored': false});
        await app.waitFor(find.text(strings.bulkFailedTitle(2)));
        final dialog = find.byType(AlertDialog);
        for (final text in [...names, 'Nothing may change now']) {
          expect(
            within(dialog, find.textContaining(text)),
            findsOneWidget,
            reason: text,
          );
        }
        expectBoth('monitored', true);
        await app.tap(within(dialog, find.widgetWithText(TextButton, 'Close')));
        await app.waitUntilGone(dialog);
        await app.waitFor(find.text(strings.selectionCount(2)));

        final listed = server.requests.length;
        await edit(
          monitoring: strings.bulkUnmonitor,
          quality: 'Ultra',
          tagChange: strings.bulkAddTags,
          tags: ['kids'],
        );
        await app.waitFor(find.text(strings.bulkAccepted(service, 2)));
        await expectEdit({
          'monitored': false,
          'qualityProfileId': 2,
          'tags': [4],
          'applyTags': 'add',
        });
        expectBoth('monitored', false);
        expectBoth('qualityProfileId', 2);
        expectBoth('tags', unorderedEquals([3, 4]));
        await app.waitUntil(
          () => server.requests
              .skip(listed)
              .any(
                (request) =>
                    request.method == 'GET' && request.path == '/api/v3/$items',
              ),
          reason: 'the library read again',
        );

        await select();
        await edit(
          monitoring: strings.bulkMonitor,
          quality: 'HD',
          tagChange: strings.bulkRemoveTags,
          tags: ['family'],
        );
        await expectEdit({
          'monitored': true,
          'qualityProfileId': 1,
          'tags': [3],
          'applyTags': 'remove',
        });
        await app.waitUntilGone(find.byTooltip(strings.selectionCancel));
        expectBoth('monitored', true);
        expectBoth('tags', [4]);

        await select();
        await edit(tagChange: strings.bulkReplaceTags);
        await expectEdit({'tags': <Object?>[], 'applyTags': 'replace'});
        await app.waitUntilGone(find.byTooltip(strings.selectionCancel));
        expectBoth('tags', isEmpty);

        await select();
        await app.tap(app.button(strings.selectionSearch));
        app.expectNoMoreWrites(fake);
        await app.confirm(strings.bulkSearchConfirm(2));
        final searched = <Object?>[];
        for (var i = 0; i < 2; i++) {
          final sent = await app.expectWrite(fake, 'POST command');
          searched.add(sent.body);
        }
        expect(
          searched,
          unorderedEquals([
            for (final id in [1, 2])
              series
                  ? {'name': 'SeriesSearch', 'seriesId': id}
                  : {
                      'name': 'MoviesSearch',
                      'movieIds': [id],
                    },
          ]),
        );
        await app.waitFor(find.text(strings.bulkSearchDone(2, 2)));
        app.expectNoMoreWrites(fake);
      }
    },
  );
}

const _all = ['Alpha', 'Bravo', 'Charlie'];

typedef Connected = ({
  FakeManaged radarrFake,
  FakeManaged sonarrFake,
  FakeServer radarrServer,
  FakeServer sonarrServer,
});

void manageTest(
  String description,
  Future<void> Function(AppHarness app, Connected servers) body,
) => appTest(description, (app) async {
  final servers = await app.connectBoth();
  await body(app, servers);
  await app.atRest([servers.radarrServer, servers.sonarrServer]);
});

Finder within(Finder outer, Finder what) =>
    find.descendant(of: outer, matching: what);

Finder releaseRow(String title) => find.widgetWithText(ReleaseRow, title);

final _seen = Expando<int>();

extension on AppHarness {
  Future<void> atRest(List<FakeServer> servers) {
    int asked() => servers.fold(
      0,
      (count, server) => count + askedBeyondPolls(server.requests),
    );
    var last = asked();
    var since = DateTime.now();
    return waitUntil(() {
      final now = asked();
      if (now != last) {
        last = now;
        since = DateTime.now();
      }
      return DateTime.now().difference(since) > const Duration(seconds: 2);
    }, reason: 'the app to ask nothing more');
  }

  Future<Connected> connectBoth() async {
    final radarrFake = FakeManaged.radarr(apiKey: key, titles: movieTitles);
    final sonarrFake = FakeManaged.sonarr(apiKey: key, titles: seriesTitles);
    final radarrServer = await serve(radarrFake.call);
    final sonarrServer = await serve(sonarrFake.call);
    await connect('radarr', films, radarrServer, apiKey: key);
    await connect('sonarr', shows, sonarrServer, apiKey: key);
    return (
      radarrFake: radarrFake,
      sonarrFake: sonarrFake,
      radarrServer: radarrServer,
      sonarrServer: sonarrServer,
    );
  }

  Finder libraryTile(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byWidgetPredicate(
      (widget) => widget is LibraryGridTile || widget is LibraryListTile,
    ),
  );

  Future<void> openMovie(String title) => _openItem(strings.tabMovies, title);

  Future<void> openSeries(String title) => _openItem(strings.tabSeries, title);

  Future<void> _openItem(String tab, String title) async {
    await goTo(strings.navLibrary);
    if (find.widgetWithText(Tab, tab).hitTestable().evaluate().isNotEmpty) {
      await openTab(tab);
    }
    await tap(libraryTile(title));
    await waitFor(find.text('An overview of $title.'));
  }

  Future<void> openSeason(int number) async {
    final menu = find.byTooltip(
      sonarr.seasonActions(
        number == 0 ? sonarr.specials : sonarr.seasonNumber(number),
      ),
    );
    await reveal(menu);
    await tap(menu);
    await tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is PopupMenuItem &&
            widget.child is Text &&
            (widget.child! as Text).data == sonarr.seasonEpisodes,
      ),
    );
    await waitFor(find.text('1. Pilot'));
  }

  Future<void> openEpisode(String title) async {
    final row = find.textContaining('. $title');
    await reveal(row);
    await tap(row);
    await waitFor(find.text('An overview of $title.'));
  }

  bool get monitored =>
      tester.widget<SwitchListTile>(find.byType(SwitchListTile).first).value;

  Future<void> choose(String label, String item) async {
    await tap(
      find.descendant(
        of: find.widgetWithText(InputDecorator, label),
        matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
      ),
    );
    await tap(find.text(item).last);
  }

  Future<void> waitForReleases(List<String> titles) {
    final wanted = [for (final title in titles) '$title.Release'].join(', ');
    String listed() => tester
        .widgetList<ReleaseRow>(find.byType(ReleaseRow, skipOffstage: false))
        .map((row) => row.release.title)
        .join(', ');
    return waitUntil(() => listed() == wanted, reason: 'the releases $wanted');
  }

  Future<void> grab(String title) async {
    final grab = within(releaseRow(title), button(shared.releaseGrab));
    await reveal(grab);
    await tap(grab);
  }

  Future<void> confirm(String label) async {
    final dialog = find.byType(AlertDialog);
    await waitFor(dialog);
    final scrollable = find.descendant(
      of: dialog,
      matching: find.byType(Scrollable),
    );
    if (scrollable.evaluate().isNotEmpty) {
      final position = tester.state<ScrollableState>(scrollable.first).position;
      position.jumpTo(position.maxScrollExtent);
      await settle();
    }
    await tap(find.descendant(of: dialog, matching: button(label)));
  }

  Future<ManageWrite> expectWrite(
    FakeManaged fake,
    String line, {
    Map<String, Object?>? body,
  }) async {
    final number = _seen[fake] ?? 0;
    _seen[fake] = number + 1;
    await waitUntil(
      () => fake.writes.length > number,
      reason: line,
      thenSettle: false,
    );
    final sent = fake.writes[number];
    expect(sent.line, line);
    if (body != null) expect(sent.body, body, reason: line);
    await settle();
    return sent;
  }

  void expectNoMoreWrites(FakeManaged fake) => expect(
    fake.writes.skip(_seen[fake] ?? 0).map((write) => write.line),
    isEmpty,
  );
}
