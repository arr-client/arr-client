/// User story 4, "Watch and fix downloads in progress" (spec.md), in the
/// running app on a device, against a Radarr and a Sonarr that the test runs on
/// the device itself: the queue, removal and "grab now", manual import, history
/// and blocklist.
///
/// A change is asserted by what the server received, and each is followed by a
/// check that nothing else was sent. The services are saved without going
/// through their forms, which `connect_test.dart` covers.
library;

import 'package:arr_client/features/library/library_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:sonarr/sonarr_module.dart';
import 'package:ui/ui.dart';

import 'support/fake_activity.dart';
import 'support/fake_server.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';

/// The names the services are saved under, which no tab or button has.
const films = 'Reels';
const shows = 'Box sets';

/// A pause longer than two of the queue's reads.
const twoReads = Duration(seconds: 10);

final shared = lookupUiLocalizations(const Locale('en'));

void main() {
  // Scenario 1.
  appTest('shows the downloads of every library server, and reads them again '
      'only while they are shown', (app) async {
    final radarr = FakeActivity.movies(apiKey: key)
      ..download(1, 'Anchor.Active', more: {'timeleft': '00:10:00'});
    final sonarr = FakeActivity.series(apiKey: key)
      ..download(
        1,
        'Harbor.Active',
        more: {
          'size': 1000000000,
          'sizeleft': 750000000,
          'timeleft': '01:30:00',
          'quality': FakeActivity.quality(3, 'WEBDL-1080p'),
          'downloadClient': 'SABnzbd',
          'protocol': 'usenet',
        },
      );
    final (:reels, :boxes) = await app.both(radarr, sonarr);
    await app.goTo(strings.navActivity);

    Finder radarrRow(int id) => find.byKey(ValueKey(reels.entry(id)));
    Finder sonarrRow(int id) => find.byKey(ValueKey(boxes.entry(id)));
    Future<void> expectRow(Finder row, List<String> facts) async {
      for (final fact in facts) {
        await app.waitFor(within(row, find.textContaining(fact)));
      }
    }

    await expectRow(radarrRow(1), [
      'Anchor.Active',
      strings.queueDownloading,
      '50%',
      strings.queueTimeLeft('10 min'),
      'Bluray-1080p',
      'qBittorrent',
      films,
    ]);
    await expectRow(sonarrRow(1), [
      'Harbor.Active',
      strings.queueDownloading,
      '25%',
      strings.queueTimeLeft('1 h 30 min'),
      'WEBDL-1080p',
      'SABnzbd',
      shows,
    ]);

    // Without being asked, while the queue is on screen.
    radarr.queue.single
      ..['sizeleft'] = 500000000
      ..['timeleft'] = '00:04:00'
      ..['status'] = 'paused';
    sonarr.download(2, 'Harbor.Newer');
    await expectRow(radarrRow(1), [
      strings.queuePaused,
      '75%',
      strings.queueTimeLeft('4 min'),
    ]);
    await app.waitFor(find.text('Harbor.Newer'));

    // Not once another page is shown. One read may still be on its way.
    await app.goTo(strings.navMore);
    await app.idle(const Duration(seconds: 2));
    final before = (reels.server.queueReads, boxes.server.queueReads);
    await app.idle(twoReads);
    expect((reels.server.queueReads, boxes.server.queueReads), before);

    radarr.queue.single['sizeleft'] = 200000000;
    await app.goTo(strings.navActivity);
    await expectRow(radarrRow(1), ['90%']);
    app
      ..expectNoMoreChanges(radarr)
      ..expectNoMoreChanges(sonarr);
  });

  // Scenario 2.
  appTest('shows in full the reasons each server gives for a download', (
    app,
  ) async {
    const clientError =
        'The download is stalled with no connections, and the download client '
        'has tried every tracker it knows of without finding a single peer';
    const first =
        'No files found are eligible for import in '
        '/fake/downloads/complete/Anchor.Stuck.2001.1080p.BluRay.x264-GROUP';
    const second =
        'Found matching movie via grab history, but release was matched to '
        'movie by id. Automatic import is not possible. See the FAQ for more '
        'information about how to import it by hand';
    const titleOnly =
        'One or more episodes expected in this release were not '
        'imported or are missing from it';
    final radarr = FakeActivity.movies(apiKey: key)
      ..download(
        1,
        'Anchor.Stuck',
        more: {
          'status': 'warning',
          'trackedDownloadStatus': 'error',
          'errorMessage': clientError,
          'statusMessages': [
            {
              'title': 'Anchor.Stuck',
              'messages': [first, second],
            },
          ],
        },
      );
    final sonarr = FakeActivity.series(apiKey: key)
      ..download(
        1,
        'Harbor.Stuck',
        more: {
          'status': 'completed',
          'trackedDownloadStatus': 'warning',
          'trackedDownloadState': 'importPending',
          'statusMessages': [
            // Without messages of its own, the title is the reason.
            {'title': titleOnly, 'messages': <String>[]},
            {
              'title': 'Harbor.Stuck',
              'messages': [second],
            },
          ],
        },
      );
    await app.both(radarr, sonarr);
    await app.goTo(strings.navActivity);

    for (final (title, severity, reasons) in [
      (
        'Anchor.Stuck',
        strings.queueSeverityError,
        [clientError, first, second],
      ),
      ('Harbor.Stuck', strings.queueSeverityWarning, [titleOnly, second]),
    ]) {
      await app.show(find.text(title));
      await app.tap(find.text(title));
      await app.waitFor(find.text(strings.queueReasons));
      expect(find.textContaining(severity), findsOneWidget);
      for (final reason in reasons) {
        await app.show(find.text(reason));
        final text = app.tester.widget<Text>(find.text(reason));
        expect(text.maxLines, isNull, reason: reason);
        expect(text.overflow, isNull, reason: reason);
      }
      await app.back();
    }
    app
      ..expectNoMoreChanges(radarr)
      ..expectNoMoreChanges(sonarr);
  });

  // Scenario 3: one entry.
  appTest('removes an entry with the choices made, and only once confirmed', (
    app,
  ) async {
    final radarr = FakeActivity.movies(apiKey: key)
      ..download(1, 'Anchor.One')
      ..download(2, 'Anchor.Two');
    final sonarr = FakeActivity.series(apiKey: key)
      ..download(1, 'Harbor.One')
      ..download(2, 'Harbor.Two');
    await app.both(radarr, sonarr);
    await app.goTo(strings.navActivity);

    CheckboxListTile choice(String label) =>
        app.tester.widget(find.widgetWithText(CheckboxListTile, label));
    Future<void> toggle(String label) => app.tap(find.text(label));
    Future<void> ask(String title) async {
      await app.show(find.text(title));
      await app.tap(find.text(title));
      await app.tap(app.button(strings.queueRemoveConfirm(1)));
      await app.waitFor(find.byType(AlertDialog));
    }

    Future<void> remove(
      FakeActivity fake,
      int id,
      Map<String, String> query,
    ) async {
      // Nothing is sent before it is confirmed.
      app.expectNoMoreChanges(fake);
      await app.confirm(strings.queueRemoveConfirm(1));
      await app.expectChange(fake, 'DELETE queue/$id', query: query);
      await app.waitFor(find.text(strings.queueEntryGone));
      await app.back();
    }

    // What is offered at first; cancelling sends nothing.
    await ask('Anchor.One');
    expect(choice(strings.queueRemoveFromClient).value, isTrue);
    expect(choice(strings.queueBlocklist).value, isFalse);
    expect(find.text(strings.queueSearchReplacement), findsNothing);
    await app.cancel();
    await app.idle(const Duration(seconds: 1));
    app.expectNoMoreChanges(radarr);

    // Kept as offered. Without a block, nothing is said about a replacement.
    await app.tap(app.button(strings.queueRemoveConfirm(1)));
    await remove(radarr, 1, {'removeFromClient': 'true', 'blocklist': 'false'});

    // Left in the client, blocked, with a replacement searched for.
    await ask('Harbor.One');
    await toggle(strings.queueRemoveFromClient);
    expect(choice(strings.queueRemoveFromClient).value, isFalse);
    await toggle(strings.queueBlocklist);
    expect(choice(strings.queueSearchReplacement).value, isTrue);
    // The server's own settings may still prevent it.
    expect(find.text(strings.queueSearchReplacementOn), findsOneWidget);
    await remove(sonarr, 1, {
      'removeFromClient': 'false',
      'blocklist': 'true',
      'skipRedownload': 'false',
    });

    // Removed from the client and blocked, without a replacement.
    await ask('Anchor.Two');
    await toggle(strings.queueBlocklist);
    await toggle(strings.queueSearchReplacement);
    expect(choice(strings.queueSearchReplacement).value, isFalse);
    await remove(radarr, 2, {
      'removeFromClient': 'true',
      'blocklist': 'true',
      'skipRedownload': 'true',
    });

    // A block taken back takes its choice about a replacement with it.
    await ask('Harbor.Two');
    await toggle(strings.queueRemoveFromClient);
    await toggle(strings.queueBlocklist);
    await toggle(strings.queueSearchReplacement);
    await toggle(strings.queueBlocklist);
    expect(find.text(strings.queueSearchReplacement), findsNothing);
    await remove(sonarr, 2, {
      'removeFromClient': 'false',
      'blocklist': 'false',
    });

    await app.waitFor(find.text(strings.queueEmpty));
    app
      ..expectNoMoreChanges(radarr)
      ..expectNoMoreChanges(sonarr);
  }, timeout: const Duration(minutes: 5));

  // Scenario 3: several entries.
  appTest('removes several selected entries, of two servers, with the same '
      'choices', (app) async {
    final radarr = FakeActivity.movies(apiKey: key)
      ..download(1, 'Anchor.Stays');
    final sonarr = FakeActivity.series(apiKey: key)
      ..download(1, 'Harbor.Stays');
    await app.both(radarr, sonarr);
    await app.goTo(strings.navActivity);

    var next = 2;
    for (final (round, toggles, query) in [
      ('first', <String>[], {'removeFromClient': 'true', 'blocklist': 'false'}),
      (
        'second',
        [strings.queueRemoveFromClient, strings.queueBlocklist],
        {
          'removeFromClient': 'false',
          'blocklist': 'true',
          'skipRedownload': 'false',
        },
      ),
      (
        'third',
        [strings.queueBlocklist, strings.queueSearchReplacement],
        {
          'removeFromClient': 'true',
          'blocklist': 'true',
          'skipRedownload': 'true',
        },
      ),
    ]) {
      final ids = [next++, next++];
      final titles = <String>[];
      for (final (fake, prefix) in [(radarr, 'Anchor'), (sonarr, 'Harbor')]) {
        for (final id in ids) {
          titles.add('$prefix.$round.$id');
          fake.download(id, titles.last);
        }
      }
      await app.show(find.text(titles.last));

      await app.show(app.button(strings.queueSelect));
      await app.tap(app.button(strings.queueSelect));
      for (final title in titles) {
        await app.show(find.text(title));
        await app.tap(find.text(title));
      }
      await app.show(app.button(strings.queueRemoveSelected));
      expect(find.text(strings.queueSelectedCount(4)), findsOneWidget);
      await app.tap(app.button(strings.queueRemoveSelected));
      await app.waitFor(find.byType(AlertDialog));
      for (final toggle in toggles) {
        await app.tap(find.text(toggle));
      }
      if (round == 'first') {
        // Cancelling sends nothing, and keeps the selection.
        await app.cancel();
        await app.idle(const Duration(seconds: 1));
        app
          ..expectNoMoreChanges(radarr)
          ..expectNoMoreChanges(sonarr);
        await app.tap(app.button(strings.queueRemoveSelected));
      }
      app
        ..expectNoMoreChanges(radarr)
        ..expectNoMoreChanges(sonarr);
      await app.confirm(strings.queueRemoveConfirm(4));
      for (final fake in [radarr, sonarr]) {
        await app.expectChange(
          fake,
          'DELETE queue/bulk',
          query: query,
          body: {'ids': ids},
        );
      }
      for (final title in titles) {
        await app.waitUntilGone(find.text(title));
      }
    }

    // What was never selected is still there.
    await app.show(find.text('Anchor.Stays'));
    await app.show(find.text('Harbor.Stays'));
    app
      ..expectNoMoreChanges(radarr)
      ..expectNoMoreChanges(sonarr);
  }, timeout: const Duration(minutes: 5));

  // Scenario 3: "grab now".
  appTest('grabs a delayed release at once, from the queue and from its '
      'details', (app) async {
    final radarr = FakeActivity.movies(apiKey: key)
      ..download(1, 'Anchor.Active')
      ..delayed(2, 'Anchor.Delayed');
    final sonarr = FakeActivity.series(apiKey: key)
      ..download(1, 'Harbor.Active')
      ..delayed(2, 'Harbor.Delayed');
    final (:reels, :boxes) = await app.both(radarr, sonarr);
    await app.goTo(strings.navActivity);

    Finder grabOf(String title) => find.ancestor(
      of: find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.semanticsLabel == strings.queueGrabNowOf(title),
      ),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );

    await app.show(find.text('Harbor.Delayed'));
    await app.show(find.text('Anchor.Active'));
    // Offered for what is delayed only.
    expect(
      within(
        find.byKey(ValueKey(reels.entry(1))),
        find.text(strings.queueGrabNow),
      ),
      findsNothing,
    );
    expect(
      within(
        find.byKey(ValueKey(reels.entry(2))),
        find.text(strings.queueDelayed),
      ),
      findsOneWidget,
    );

    await app.show(grabOf('Anchor.Delayed'));
    await app.tap(grabOf('Anchor.Delayed'));
    await app.expectChange(radarr, 'POST queue/grab/2');
    await app.waitUntilGone(grabOf('Anchor.Delayed'));
    app.expectNoMoreChanges(sonarr);

    await app.show(find.text('Harbor.Active'));
    await app.tap(find.text('Harbor.Active'));
    await app.waitFor(app.button(strings.queueRemoveConfirm(1)));
    expect(app.button(strings.queueGrabNow), findsNothing);
    await app.back();

    await app.show(find.text('Harbor.Delayed'));
    await app.tap(find.text('Harbor.Delayed'));
    await app.waitFor(app.button(strings.queueRemoveConfirm(1)));
    await app.show(app.button(strings.queueGrabNow));
    await app.tap(app.button(strings.queueGrabNow));
    await app.expectChange(sonarr, 'POST queue/grab/2');
    await app.waitUntilGone(app.button(strings.queueGrabNow));
    expect(
      boxes.server.requests.where(
        (request) => request.path == '/api/v3/queue/grab/1',
      ),
      isEmpty,
    );
    app
      ..expectNoMoreChanges(radarr)
      ..expectNoMoreChanges(sonarr);
  });

  // Scenario 4: movies.
  appTest('imports movie files by hand, with the movie, quality and language '
      'corrected', (app) async {
    final radarr = FakeActivity.movies(apiKey: key)
      ..download(1, 'Anchor.Finished', more: _awaitingImport);
    String path(String file) => '/fake/downloads/finished/$file.mkv';
    final recorded = {
      ...FakeActivity.quality(5, 'WEBDL-720p'),
      'revision': {'version': 2, 'real': 0},
    };
    Map<String, Object?> file(
      int id,
      String name, {
      int? movie,
      List<String> rejections = const [],
      String? releaseGroup,
    }) => {
      'id': id,
      'path': path(name),
      'folderName': 'finished',
      'size': 1000000,
      'downloadId': 'radarr-1',
      'movie': ?(movie == null ? null : {'id': movie}),
      'quality': recorded,
      'languages': [FakeActivity.english],
      'releaseGroup': ?releaseGroup,
      'rejections': [
        for (final reason in rejections) {'reason': reason},
      ],
    };
    radarr.importFiles.addAll([
      file(1, 'feature', movie: 1, releaseGroup: 'GRP'),
      file(2, 'unknown', rejections: ['Unknown Movie']),
      file(3, 'sample', movie: 1, rejections: ['Sample']),
    ]);
    final server = await app.serve(radarr.call);
    await app.link(radarr, films, server);

    final import = _Import(app, path);
    await import.open(
      'Anchor.Finished',
      warning: strings.manualImportWarningMovie(films),
      downloadId: 'radarr-1',
      server: server,
    );
    final anchor = strings.manualImportTitleYear('Amber Anchor', '2001');
    final badger = strings.manualImportTitleYear('Brisk Badger', '2002');

    // The server's matches and rejections.
    await app.show(import.value('feature', strings.manualImportMovie, anchor));
    await app.show(
      import.value('feature', strings.manualImportQuality, 'WEBDL-720p'),
    );
    await app.show(
      import.value('feature', strings.manualImportLanguages, 'English'),
    );
    await app.show(import.of('unknown', find.text('Unknown Movie')));
    await app.show(
      import.of('unknown', find.text(strings.manualImportNeedsMovie)),
    );
    expect(import.box('unknown').onChanged, isNull);
    await app.show(import.of('sample', find.text('Sample')));
    expect(
      import.of('sample', find.text(strings.manualImportRejected)),
      findsOneWidget,
    );
    app.expectNoMoreChanges(radarr);

    Map<String, Object?> entry(
      int id,
      String name, {
      required int movie,
      required Object quality,
      required Map<String, Object?> language,
    }) => {
      'id': id,
      'path': path(name),
      'downloadId': 'radarr-1',
      'quality': quality,
      'languages': [language],
      if (name == 'feature') 'releaseGroup': 'GRP',
      'movieId': movie,
    };

    // Another movie, which the server checks.
    await import.correct('feature', strings.manualImportMovie);
    await app.tap(within(find.byType(Dialog), find.text(badger)));
    await app.expectChange(
      radarr,
      'POST manualimport',
      body: [
        entry(
          1,
          'feature',
          movie: 2,
          quality: recorded,
          language: FakeActivity.english,
        ),
      ],
    );
    await app.show(import.value('feature', strings.manualImportMovie, badger));

    // Another quality: as the server defines it, with the file's revision.
    final corrected = {
      'quality': FakeActivity.definition(3, 'WEBDL-1080p', 1080),
      'revision': {'version': 2, 'real': 0},
    };
    await import.correct('feature', strings.manualImportQuality);
    await app.tap(find.text('WEBDL-1080p'));
    await app.expectChange(
      radarr,
      'POST manualimport',
      body: [
        entry(
          1,
          'feature',
          movie: 2,
          quality: corrected,
          language: FakeActivity.english,
        ),
      ],
    );
    await app.show(
      import.value('feature', strings.manualImportQuality, 'WEBDL-1080p'),
    );

    // Another language. "Any" is none a file can be in.
    await import.correct('feature', strings.manualImportLanguages);
    await app.waitFor(find.widgetWithText(CheckboxListTile, 'German'));
    expect(find.text('Any'), findsNothing);
    await app.tap(find.widgetWithText(CheckboxListTile, 'English'));
    await app.tap(find.widgetWithText(CheckboxListTile, 'German'));
    await app.tap(app.button(strings.manualImportUse));
    await app.expectChange(
      radarr,
      'POST manualimport',
      body: [
        entry(
          1,
          'feature',
          movie: 2,
          quality: corrected,
          language: FakeActivity.german,
        ),
      ],
    );
    await app.show(
      import.value('feature', strings.manualImportLanguages, 'German'),
    );

    // The file the server could not match.
    await import.correct('unknown', strings.manualImportMovie);
    await app.tap(within(find.byType(Dialog), find.text(anchor)));
    await app.expectChange(
      radarr,
      'POST manualimport',
      body: [
        entry(
          2,
          'unknown',
          movie: 1,
          quality: recorded,
          language: FakeActivity.english,
        ),
      ],
    );
    await app.show(import.value('unknown', strings.manualImportMovie, anchor));

    // All three, one of them rejected, which is said; then cancelled.
    for (final name in ['feature', 'unknown', 'sample']) {
      await import.select(name);
    }
    await app.tap(app.button(strings.manualImportAction(3)));
    await app.waitFor(find.byType(AlertDialog));
    for (final said in [
      strings.manualImportConsequenceRejected(1),
      strings.manualImportConsequenceRemoval,
    ]) {
      expect(
        within(find.byType(AlertDialog), find.textContaining(said)),
        findsOneWidget,
        reason: said,
      );
    }
    await app.cancel();
    await app.idle(const Duration(seconds: 1));
    app.expectNoMoreChanges(radarr);

    // The two chosen, once the consequences have been read.
    await import.select('sample');
    await import.confirmRead(
      radarr,
      count: 2,
      said: [
        strings.manualImportConsequenceMovie(films),
        strings.manualImportConsequenceUnchosen(1),
        strings.manualImportConsequenceVideoFolder,
        strings.manualImportConsequence(films),
      ],
    );
    await app.expectChange(
      radarr,
      'POST command',
      body: {
        'name': 'ManualImport',
        'importMode': 'auto',
        'files': [
          {
            'path': path('feature'),
            'downloadId': 'radarr-1',
            'quality': corrected,
            'languages': [FakeActivity.german],
            'releaseGroup': 'GRP',
            'movieId': 2,
            'folderName': 'finished',
          },
          {
            'path': path('unknown'),
            'downloadId': 'radarr-1',
            'quality': recorded,
            'languages': [FakeActivity.english],
            'movieId': 1,
            'folderName': 'finished',
          },
        ],
      },
    );
    await import.expectFinished(films, server);
    app.expectNoMoreChanges(radarr);
  }, timeout: const Duration(minutes: 5));

  // Scenario 4: episodes.
  appTest('imports episode files by hand, with the series, episodes, quality '
      'and language corrected', (app) async {
    final sonarr = FakeActivity.series(apiKey: key)
      ..download(1, 'Harbor.Finished', more: _awaitingImport);
    String path(String file) => '/fake/downloads/finished/$file.mkv';
    final recorded = FakeActivity.quality(5, 'WEBDL-720p');
    Map<String, Object?> file(
      int id,
      String name, {
      int? episode,
      List<String> rejections = const [],
    }) => {
      'id': id,
      'path': path(name),
      'folderName': 'finished',
      'size': 1000000,
      'downloadId': 'sonarr-1',
      if (episode != null) ...{
        'series': {'id': 1},
        'seasonNumber': 1,
        'episodes': [
          {'id': episode},
        ],
      },
      'quality': recorded,
      'languages': [FakeActivity.english],
      'rejections': [
        for (final reason in rejections) {'reason': reason},
      ],
    };
    sonarr.importFiles.addAll([
      file(1, 'matched', episode: 1),
      file(2, 'unknown', rejections: ['Unknown Series']),
      file(3, 'spare', episode: 3),
    ]);
    final server = await app.serve(sonarr.call);
    await app.link(sonarr, shows, server);

    final import = _Import(app, path);
    await import.open(
      'Harbor.Finished',
      warning: strings.manualImportWarningSeries(shows),
      downloadId: 'sonarr-1',
      server: server,
    );
    final harbor = strings.manualImportTitleYear('Harbor Lights', '2010');
    String episode(int number) => strings.manualImportEpisode(
      '01',
      '0$number',
      FakeActivity.episodeTitles[number - 1],
    );

    await app.show(import.value('matched', strings.manualImportSeries, harbor));
    await app.show(
      import.value('matched', strings.manualImportEpisodes, episode(1)),
    );
    await app.show(import.of('unknown', find.text('Unknown Series')));
    await app.show(
      import.of('unknown', find.text(strings.manualImportNeedsSeries)),
    );
    expect(import.box('unknown').onChanged, isNull);

    Map<String, Object?> entry(
      int id,
      String name, {
      required int episodeId,
      required Object quality,
      required Map<String, Object?> language,
      bool season = true,
    }) => {
      'id': id,
      'path': path(name),
      'downloadId': 'sonarr-1',
      'quality': quality,
      'languages': [language],
      'seriesId': 1,
      if (season) 'seasonNumber': 1,
      'episodeIds': [episodeId],
    };

    // Another episode, quality and language, each checked by the server.
    await import.correct('matched', strings.manualImportEpisodes);
    await app.tap(find.widgetWithText(CheckboxListTile, episode(1)));
    await app.tap(find.widgetWithText(CheckboxListTile, episode(2)));
    await app.tap(app.button(strings.manualImportUse));
    await app.expectChange(
      sonarr,
      'POST manualimport',
      body: [
        entry(
          1,
          'matched',
          episodeId: 2,
          quality: recorded,
          language: FakeActivity.english,
        ),
      ],
    );
    await app.show(
      import.value('matched', strings.manualImportEpisodes, episode(2)),
    );

    final corrected = {
      'quality': FakeActivity.definition(3, 'WEBDL-1080p', 1080),
    };
    await import.correct('matched', strings.manualImportQuality);
    await app.tap(find.text('WEBDL-1080p'));
    await app.expectChange(
      sonarr,
      'POST manualimport',
      body: [
        entry(
          1,
          'matched',
          episodeId: 2,
          quality: corrected,
          language: FakeActivity.english,
        ),
      ],
    );
    await app.show(
      import.value('matched', strings.manualImportQuality, 'WEBDL-1080p'),
    );

    await import.correct('matched', strings.manualImportLanguages);
    await app.tap(find.widgetWithText(CheckboxListTile, 'English'));
    await app.tap(find.widgetWithText(CheckboxListTile, 'German'));
    await app.tap(app.button(strings.manualImportUse));
    await app.expectChange(
      sonarr,
      'POST manualimport',
      body: [
        entry(
          1,
          'matched',
          episodeId: 2,
          quality: corrected,
          language: FakeActivity.german,
        ),
      ],
    );
    await app.show(
      import.value('matched', strings.manualImportLanguages, 'German'),
    );

    // A series alone is nothing the server can check; its episode then is.
    await import.correct('unknown', strings.manualImportSeries);
    await app.tap(within(find.byType(Dialog), find.text(harbor)));
    await app.show(
      import.of('unknown', find.text(strings.manualImportNeedsEpisodes)),
    );
    app.expectNoMoreChanges(sonarr);
    await import.correct('unknown', strings.manualImportEpisodes);
    await app.tap(find.widgetWithText(CheckboxListTile, episode(1)));
    await app.tap(app.button(strings.manualImportUse));
    await app.expectChange(
      sonarr,
      'POST manualimport',
      body: [
        entry(
          2,
          'unknown',
          episodeId: 1,
          quality: recorded,
          language: FakeActivity.english,
          season: false,
        ),
      ],
    );
    await app.show(
      import.value('unknown', strings.manualImportEpisodes, episode(1)),
    );

    await import.select('matched');
    await import.select('unknown');
    await import.confirmRead(
      sonarr,
      count: 2,
      said: [
        strings.manualImportConsequenceSeries(shows),
        strings.manualImportConsequenceUnchosen(1),
        strings.manualImportConsequenceVideoFolder,
        strings.manualImportConsequence(shows),
      ],
    );
    Map<String, Object?> sent(
      String name, {
      required int episodeId,
      required Object quality,
      required Map<String, Object?> language,
    }) => {
      'path': path(name),
      'downloadId': 'sonarr-1',
      'quality': quality,
      'languages': [language],
      'seriesId': 1,
      'seasonNumber': 1,
      'episodeIds': [episodeId],
      'folderName': 'finished',
    };
    await app.expectChange(
      sonarr,
      'POST command',
      body: {
        'name': 'ManualImport',
        'importMode': 'auto',
        'files': [
          sent(
            'matched',
            episodeId: 2,
            quality: corrected,
            language: FakeActivity.german,
          ),
          sent(
            'unknown',
            episodeId: 1,
            quality: recorded,
            language: FakeActivity.english,
          ),
        ],
      },
    );
    await import.expectFinished(shows, server);
    app.expectNoMoreChanges(sonarr);
  }, timeout: const Duration(minutes: 5));

  // Scenario 5: overall.
  appTest('lists the history of every server newest first, and marks a grab as '
      'failed', (app) async {
    final radarr = FakeActivity.movies(apiKey: key);
    final sonarr = FakeActivity.series(apiKey: key);
    DateTime day(int number) => DateTime.utc(2026, 1, number, 12);
    // In no order: the two servers' events fall between each other.
    radarr
      ..event(1, 'movieFileDeleted', 'Anchor.Deleted', day(2))
      ..event(2, 'grabbed', 'Anchor.Grabbed', day(10))
      ..event(3, 'downloadFailed', 'Anchor.Failed', day(6))
      ..event(4, 'downloadFolderImported', 'Anchor.Imported', day(9))
      ..event(5, 'movieFileRenamed', 'Anchor.Renamed', day(4));
    sonarr
      ..event(1, 'episodeFileRenamed', 'Harbor.Renamed', day(5))
      ..event(2, 'grabbed', 'Harbor.Grabbed', day(11))
      ..event(3, 'downloadFolderImported', 'Harbor.Imported', day(8))
      ..event(4, 'episodeFileDeleted', 'Harbor.Deleted', day(3))
      ..event(5, 'downloadFailed', 'Harbor.Failed', day(7));
    final (:reels, :boxes) = await app.both(radarr, sonarr);
    await app.goTo(strings.navActivity);
    await app.openTab(strings.tabHistory);

    Finder row((_Linked, int) event) =>
        find.byKey(ValueKey((event.$1.id, event.$2)));
    final newestFirst = [
      (boxes, 2, 'Harbor.Grabbed', strings.historyGrabbed),
      (reels, 2, 'Anchor.Grabbed', strings.historyGrabbed),
      (reels, 4, 'Anchor.Imported', strings.historyImported),
      (boxes, 3, 'Harbor.Imported', strings.historyImported),
      (boxes, 5, 'Harbor.Failed', strings.historyFailed),
      (reels, 3, 'Anchor.Failed', strings.historyFailed),
      (boxes, 1, 'Harbor.Renamed', strings.historyRenamed),
      (reels, 5, 'Anchor.Renamed', strings.historyRenamed),
      (boxes, 4, 'Harbor.Deleted', strings.historyDeleted),
      (reels, 1, 'Anchor.Deleted', strings.historyDeleted),
    ];
    await app.expectEvents([
      for (final (service, id, title, label) in newestFirst)
        (ValueKey((service.id, id)), title, label),
    ]);
    for (final linked in [reels, boxes]) {
      final read = linked.server.requests.lastWhere(
        (request) => request.path == '/api/v3/history',
      );
      expect(read.query['sortKey'], ['date']);
      expect(read.query['sortDirection'], ['descending']);
    }

    for (final (linked, fake, other) in [
      (boxes, sonarr, radarr),
      (reels, radarr, sonarr),
    ]) {
      final mark = within(
        row((linked, 2)),
        app.button(strings.historyMarkFailed),
      );
      await app.show(mark);
      await app.tap(mark);
      await app.waitFor(find.byType(AlertDialog));
      await app.cancel();
      await app.idle(const Duration(seconds: 1));
      app.expectNoMoreChanges(fake);
      await app.tap(mark);
      app.expectNoMoreChanges(fake);
      await app.confirm(strings.historyMarkFailed);
      await app.expectChange(fake, 'POST history/failed/2');
      app.expectNoMoreChanges(other);
    }
  });

  // Scenario 5: of one item.
  appTest('lists the history of a movie, a series and an episode newest first, '
      'and marks a grab of each as failed', (app) async {
    final radarr = FakeActivity.movies(apiKey: key);
    final sonarr = FakeActivity.series(apiKey: key);
    DateTime day(int number) => DateTime.utc(2026, 1, number, 12);
    // More than an item's page shows, in no order.
    for (final (fake, name, renamed, deleted) in [
      (radarr, 'Anchor', 'movieFileRenamed', 'movieFileDeleted'),
      (sonarr, 'Harbor', 'episodeFileRenamed', 'episodeFileDeleted'),
    ]) {
      fake
        ..event(1, deleted, '$name.Deleted', day(3))
        ..event(2, 'grabbed', '$name.Grabbed', day(8))
        ..event(3, 'downloadFailed', '$name.Failed', day(5))
        ..event(4, 'downloadFolderImported', '$name.Imported', day(7))
        ..event(5, renamed, '$name.Renamed', day(4))
        ..event(6, 'grabbed', '$name.First.Grab', day(2));
    }
    final (:reels, :boxes) = await app.both(radarr, sonarr);
    final movie = await RadarrLocalizations.delegate.load(const Locale('en'));
    final series = await SonarrLocalizations.delegate.load(const Locale('en'));

    List<(Key, String, String)> events(String name) => [
      for (final (id, kind, label) in [
        (2, 'Grabbed', strings.historyGrabbed),
        (4, 'Imported', strings.historyImported),
        (3, 'Failed', strings.historyFailed),
        (5, 'Renamed', strings.historyRenamed),
        (1, 'Deleted', strings.historyDeleted),
        (6, 'First.Grab', strings.historyGrabbed),
      ])
        (ValueKey(id), '$name.$kind', label),
    ];

    /// On the whole history of an item: its events, and a grab marked.
    Future<void> check(FakeActivity fake, String name, int grab) async {
      await app.waitFor(find.text(strings.itemHistory));
      await app.expectEvents(events(name));
      final mark = within(
        find.byKey(ValueKey(grab)),
        app.button(strings.historyMarkFailed),
      );
      await app.show(mark);
      await app.tap(mark);
      app.expectNoMoreChanges(fake);
      await app.confirm(strings.historyMarkFailed);
      await app.expectChange(fake, 'POST history/failed/$grab');
    }

    ReceivedRequest lastRead(FakeServer server, String path) =>
        server.requests.lastWhere((request) => request.path == '/api/v3/$path');

    await app.goTo(strings.navLibrary);
    await app.openTab(strings.tabMovies);
    await app.tap(app.libraryItem('Amber Anchor'));
    await app.waitFor(find.text('An overview of Amber Anchor.'));
    await app.show(app.button(movie.movieShowAllHistory));
    await app.tap(app.button(movie.movieShowAllHistory));
    await check(radarr, 'Anchor', 2);
    expect(lastRead(reels.server, 'history/movie').query['movieId'], ['1']);
    await app.back();
    await app.back();

    await app.openTab(strings.tabSeries);
    await app.tap(app.libraryItem('Harbor Lights'));
    await app.waitFor(find.text('An overview of Harbor Lights.'));
    await app.show(app.button(series.showAllHistory));
    await app.tap(app.button(series.showAllHistory));
    await check(sonarr, 'Harbor', 6);
    expect(lastRead(boxes.server, 'history/series').query['seriesId'], ['1']);
    await app.back();

    // One episode of it.
    await app.show(find.text('Season 1'));
    await app.tap(find.text('Season 1'));
    await app.tap(find.text('1. First Light'));
    await app.waitFor(find.text('First Light'));
    await app.show(app.button(series.showAllHistory));
    await app.tap(app.button(series.showAllHistory));
    await check(sonarr, 'Harbor', 2);
    expect(lastRead(boxes.server, 'history').query['episodeId'], ['1']);
    app
      ..expectNoMoreChanges(radarr)
      ..expectNoMoreChanges(sonarr);
  }, timeout: const Duration(minutes: 5));

  // Scenario 6.
  appTest('shows why releases are blocked, and removes one or several once '
      'confirmed', (app) async {
    final radarr = FakeActivity.movies(apiKey: key);
    final sonarr = FakeActivity.series(apiKey: key);
    DateTime day(int number) => DateTime.utc(2026, 1, number, 12);
    radarr
      ..block(1, 'Anchor.Blocked.One', day(9), 'The download failed')
      ..block(2, 'Anchor.Blocked.Two', day(7), 'Manually marked as failed')
      ..block(3, 'Anchor.Blocked.Three', day(5), 'Found a fake file');
    sonarr
      ..block(1, 'Harbor.Blocked.One', day(8), 'Not enough seeders')
      ..block(2, 'Harbor.Blocked.Two', day(6), 'The archive was damaged');
    final (:reels, :boxes) = await app.both(radarr, sonarr);
    await app.goTo(strings.navMore);
    await app.tap(find.widgetWithText(ListTile, strings.moreBlocklist));

    Finder row(_Linked linked, int id) =>
        find.byKey(ValueKey(linked.entry(id)));
    for (final (linked, fake) in [(reels, radarr), (boxes, sonarr)]) {
      for (final record in fake.blocklist) {
        final title = find.text(record['sourceTitle']! as String);
        await app.show(title);
        expect(
          within(
            row(linked, record['id']! as int),
            find.text(strings.historyReason(record['message']! as String)),
          ),
          findsOneWidget,
          reason: record['sourceTitle']! as String,
        );
      }
    }

    // One, after confirmation.
    final one = within(
      row(reels, 1),
      app.button(strings.blocklistRemoveConfirm(1)),
    );
    await app.show(one);
    await app.tap(one);
    await app.waitFor(find.byType(AlertDialog));
    await app.cancel();
    await app.idle(const Duration(seconds: 1));
    app.expectNoMoreChanges(radarr);
    await app.tap(one);
    app.expectNoMoreChanges(radarr);
    await app.confirm(strings.blocklistRemoveConfirm(1));
    await app.expectChange(radarr, 'DELETE blocklist/1');
    await app.waitUntilGone(find.text('Anchor.Blocked.One'));
    app.expectNoMoreChanges(sonarr);

    // Several, of both servers: each is told of its own.
    await app.show(app.button(strings.queueSelect));
    await app.tap(app.button(strings.queueSelect));
    for (final title in [
      'Anchor.Blocked.Two',
      'Anchor.Blocked.Three',
      'Harbor.Blocked.One',
    ]) {
      await app.show(find.text(title));
      await app.tap(find.text(title));
    }
    await app.show(app.button(strings.queueRemoveSelected));
    await app.tap(app.button(strings.queueRemoveSelected));
    await app.waitFor(find.byType(AlertDialog));
    await app.cancel();
    await app.idle(const Duration(seconds: 1));
    app
      ..expectNoMoreChanges(radarr)
      ..expectNoMoreChanges(sonarr);
    await app.tap(app.button(strings.queueRemoveSelected));
    await app.confirm(strings.blocklistRemoveConfirm(3));
    await app.expectChange(
      radarr,
      'DELETE blocklist/bulk',
      body: {
        'ids': [2, 3],
      },
    );
    await app.expectChange(sonarr, 'DELETE blocklist/1');
    for (final title in [
      'Anchor.Blocked.Two',
      'Anchor.Blocked.Three',
      'Harbor.Blocked.One',
    ]) {
      await app.waitUntilGone(find.text(title));
    }
    await app.show(find.text('Harbor.Blocked.Two'));
    app
      ..expectNoMoreChanges(radarr)
      ..expectNoMoreChanges(sonarr);
  });
}

/// A finished download that the server did not import by itself.
const _awaitingImport = <String, Object?>{
  'status': 'completed',
  'trackedDownloadStatus': 'warning',
  'trackedDownloadState': 'importBlocked',
  'sizeleft': 0,
  'statusMessages': [
    {
      'title': 'Finished',
      'messages': ['Automatic import is not possible'],
    },
  ],
};

Finder within(Finder outer, Finder what) =>
    find.descendant(of: outer, matching: what);

/// A saved service.
typedef _Linked = ({String id, FakeServer server});

extension on _Linked {
  /// The key of its queue or blocklist entry [id].
  ({String instanceId, int id}) entry(int id) => (instanceId: this.id, id: id);
}

extension on FakeServer {
  int get queueReads =>
      requests.where((request) => request.path == '/api/v3/queue').length;
}

/// The manual import screen, whose files are at [path] of their names.
class _Import {
  _Import(this.app, this.path);

  final AppHarness app;
  final String Function(String name) path;

  /// Opens the import of the download [title] from its queue entry.
  Future<void> open(
    String title, {
    required String warning,
    required String downloadId,
    required FakeServer server,
  }) async {
    await app.goTo(strings.navActivity);
    await app.tap(find.text(title));
    await app.waitFor(find.text(strings.queueNeedsManualImport));
    await app.tap(app.button(strings.manualImportOpen));
    await app.waitFor(find.text(warning));
    final read = server.requests.singleWhere(
      (request) => request.path == '/api/v3/manualimport',
    );
    expect(read.method, 'GET');
    expect(read.query, {
      'downloadId': [downloadId],
      'filterExistingFiles': ['true'],
    });
  }

  Finder of(String name, Finder what) =>
      within(find.byKey(ValueKey(path(name))), what);

  /// What the file [name] says under [label].
  Finder value(String name, String label, String value) =>
      of(name, within(find.widgetWithText(ListTile, label), find.text(value)));

  Finder _box(String name) =>
      find.widgetWithText(CheckboxListTile, '$name.mkv');

  CheckboxListTile box(String name) => app.tester.widget(_box(name));

  Future<void> correct(String name, String label) async {
    final fact = of(name, find.widgetWithText(ListTile, label));
    await app.show(fact);
    // Not until the server has answered the correction before.
    await app.waitUntil(
      () => app.tester.widget<ListTile>(fact).onTap != null,
      reason: 'to correct the $label of $name',
    );
    await app.tap(fact);
  }

  /// Marks the file [name] for import, or no longer.
  Future<void> select(String name) async {
    await app.show(_box(name));
    final before = box(name).value;
    await app.waitUntil(
      () => box(name).onChanged != null,
      reason: 'to select $name',
    );
    await app.tap(_box(name));
    await app.waitUntil(
      () => box(name).value != before,
      reason: '$name selected or not',
    );
  }

  /// Asks to import [count] files, at a text size at which what the import
  /// does cannot all be in sight: it is [said], and can only be confirmed once
  /// read to its end.
  Future<void> confirmRead(
    FakeActivity fake, {
    required int count,
    required List<String> said,
  }) async {
    app.tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(app.tester.platformDispatcher.clearTextScaleFactorTestValue);
    await app.settle();
    await app.tap(app.button(strings.manualImportAction(count)));
    final dialog = find.byType(AlertDialog);
    await app.waitFor(dialog);
    for (final consequence in said) {
      expect(
        within(dialog, find.textContaining(consequence)),
        findsOneWidget,
        reason: consequence,
      );
    }
    final confirm = within(
      dialog,
      app.button(strings.manualImportAction(count)),
    );
    bool enabled() =>
        app.tester.widget<ButtonStyleButton>(confirm).onPressed != null;
    expect(enabled(), isFalse, reason: 'before reading');
    app.expectNoMoreChanges(fake);

    // Read as a user does, a bit at a time.
    final text = within(dialog, find.byType(Scrollable)).first;
    for (var drags = 0; !enabled() && drags < 40; drags++) {
      await app.tester.drag(text, const Offset(0, -150));
      await app.settle();
    }
    expect(enabled(), isTrue, reason: 'after reading');
    app.expectNoMoreChanges(fake);
    await app.tap(confirm);
    app.tester.platformDispatcher.clearTextScaleFactorTestValue();
    await app.settle();
  }

  /// The command is followed to its end.
  Future<void> expectFinished(String name, FakeServer server) async {
    await app.show(find.text(strings.manualImportSucceeded(name)));
    expect(
      server.requests.map((request) => request.path),
      contains('/api/v3/command/1'),
    );
  }
}

/// How many changes of each server the test has looked at.
final _seen = Expando<int>();

extension on AppHarness {
  /// Saves the service [fake] as [name] and has it probed.
  Future<_Linked> link(
    FakeActivity fake,
    String name,
    FakeServer server,
  ) async => (
    id: await connect(fake.type, name, server, apiKey: fake.apiKey),
    server: server,
  );

  /// Serves and saves a Radarr and a Sonarr.
  Future<({_Linked reels, _Linked boxes})> both(
    FakeActivity radarr,
    FakeActivity sonarr,
  ) async => (
    reels: await link(radarr, films, await serve(radarr.call)),
    boxes: await link(sonarr, shows, await serve(sonarr.call)),
  );

  /// The poster or row of [title] in the library.
  Finder libraryItem(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byWidgetPredicate(
      (widget) => widget is LibraryGridTile || widget is LibraryListTile,
    ),
  );

  /// Lets [time] pass, with frames drawn and requests answered.
  Future<void> idle(Duration time) async {
    final end = DateTime.now().add(time);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Scrolls the page on top, from its start, until [finder] is on it; waits
  /// for it where it is on none of it yet.
  Future<void> show(Finder finder) async {
    // Not that of a snack bar, which scrolls too and is over the page.
    final vertical = find
        .byElementPredicate(
          (element) => switch (element.widget) {
            Scrollable(axisDirection: AxisDirection.down) =>
              element.findAncestorWidgetOfExactType<SnackBar>() == null,
            _ => false,
          },
        )
        .hitTestable();
    final end = DateTime.now().add(const Duration(seconds: 30));
    while (true) {
      await waitFor(vertical);
      final position = tester.state<ScrollableState>(vertical.last).position
        ..jumpTo(0);
      await settle();
      while (finder.evaluate().isEmpty &&
          position.pixels < position.maxScrollExtent) {
        position.jumpTo(
          (position.pixels + 250).clamp(0, position.maxScrollExtent),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (finder.evaluate().isNotEmpty) break;
      if (DateTime.now().isAfter(end)) await waitFor(finder);
    }
    await tester.ensureVisible(finder);
    await settle();
  }

  /// Expects the events [newestFirst] (their row, release and what happened),
  /// each above the next, and a way to mark the grabs only.
  Future<void> expectEvents(List<(Key, String, String)> newestFirst) async {
    Key? above;
    for (final (key, title, label) in newestFirst) {
      final row = find.byKey(key);
      await show(find.text(title));
      expect(within(row, find.text(title)), findsOneWidget, reason: title);
      expect(within(row, find.text(label)), findsOneWidget, reason: title);
      expect(
        within(row, button(strings.historyMarkFailed)),
        label == strings.historyGrabbed ? findsOneWidget : findsNothing,
        reason: title,
      );
      if (above != null) {
        expect(
          tester.getTopLeft(find.byKey(above, skipOffstage: false)).dy,
          lessThan(tester.getTopLeft(row).dy),
          reason: 'above $title',
        );
      }
      above = key;
    }
  }

  Future<void> cancel() async {
    await tap(within(find.byType(AlertDialog), button(shared.cancel)));
    await waitUntilGone(find.byType(AlertDialog));
  }

  /// Presses the button [label] of the dialog on top.
  Future<void> confirm(String label) async {
    final dialog = find.byType(AlertDialog);
    await waitFor(dialog);
    await tap(within(dialog, button(label)));
    await waitUntilGone(dialog);
  }

  /// Waits for the next change [fake] receives, which is [line] with exactly
  /// [query] and [body].
  Future<void> expectChange(
    FakeActivity fake,
    String line, {
    Map<String, String> query = const {},
    Object? body,
  }) async {
    final number = _seen[fake] ?? 0;
    _seen[fake] = number + 1;
    await waitUntil(() => fake.changes.length > number, reason: line);
    final change = fake.changes[number];
    expect(change.line, line);
    expect(change.query, query, reason: line);
    expect(change.body, body, reason: line);
  }

  /// Expects [fake] to have received no change that was not looked at.
  void expectNoMoreChanges(FakeActivity fake) => expect([
    for (final change in fake.changes.skip(_seen[fake] ?? 0)) change.line,
  ], isEmpty);
}
