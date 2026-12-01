/// User story 8, "Music and books" (spec.md), in the running app on a device,
/// against a Lidarr and a Readarr that the test runs on the device itself.
///
/// Scenario 4 is "as in stories 4 to 6": the queue, manual import, history and
/// blocklist; the actions on artists, authors, albums and books; the calendar
/// and the wanted lists. Each is driven for music and for books.
///
/// The services are saved without going through their forms, which
/// `connect_test.dart` covers.
library;

import 'package:arr_client/features/library/library_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/lidarr_module.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readarr/readarr_module.dart';
import 'package:ui/ui.dart';

import 'support/fake_music_books.dart';
import 'support/fake_server.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';

/// The names the services are saved under, which no tab or button has.
const musicName = 'Records';
const booksName = 'Shelf';

/// The English strings of the modules and of what they share.
late LidarrLocalizations lidarr;
late ReadarrLocalizations readarr;
final shared = lookupUiLocalizations(const Locale('en'));

void main() {
  setUpAll(() async {
    lidarr = await LidarrLocalizations.delegate.load(const Locale('en'));
    readarr = await ReadarrLocalizations.delegate.load(const Locale('en'));
  });

  // Scenario 1.
  appTest('browses artists, their albums by type and the tracks with their '
      'files', (app) async {
    final music = FakeCollection.music(apiKey: key);
    final server = await app.serve(music.call);
    await app.connect('lidarr', musicName, server, apiKey: key);
    await app.goTo(strings.navLibrary);
    await app.openTab(strings.tabMusic);

    final tile = app.libraryTile('Amber Choir');
    await app.waitFor(tile);
    expect(within(tile, find.text(shared.statePartial)), findsOneWidget);
    expect(
      within(
        app.libraryTile('Brass Beacon'),
        find.text(shared.stateDownloading),
      ),
      findsOneWidget,
    );
    await app.waitForPoster(tile);

    await app.tap(tile);
    await app.waitFor(find.text('An overview of Amber Choir.'));
    await app.waitForPoster(find.byType(CustomScrollView).hitTestable());
    for (final fact in [
      shared.statePartial,
      'Standard Quality',
      'Standard Metadata',
      'family',
      '/fake/music/Amber Choir',
    ]) {
      await app.reveal(find.text(fact).first);
    }
    // Each album below the heading of its type.
    for (final (type, album, state) in [
      (lidarr.typeAlbum, 'Cedar Songs', shared.statePartial),
      (lidarr.typeEp, 'Dusk Signals', shared.stateMissing),
      (lidarr.typeSingle, 'Ember Waves', shared.stateMissing),
    ]) {
      final row = find.widgetWithText(ListTile, album);
      await app.reveal(row);
      expect(within(row, find.text(state)), findsOneWidget, reason: album);
      expect(
        app.tester.getTopLeft(find.text(type, skipOffstage: false)).dy,
        lessThan(app.tester.getTopLeft(row).dy),
        reason: type,
      );
      await app.waitForPoster(row);
    }
    expectAsked(server, [
      '/api/v1/mediacover/artist/1/poster.jpg',
      '/api/v1/mediacover/album/1/cover.jpg',
    ]);

    await app.reveal(find.text('Cedar Songs'), up: true);
    await app.tap(find.text('Cedar Songs'));
    await app.waitFor(find.text('An overview of Cedar Songs.'));
    await app.waitForPoster(find.byType(CustomScrollView).hitTestable());
    // The type and the day of the release.
    expect(
      find.textContaining('${lidarr.oneAlbum}${lidarr.separator}'),
      findsOneWidget,
    );
    expect(find.textContaining('March 4, 2011'), findsOneWidget);
    for (final (track, state) in [
      ('1. Opening', shared.stateDownloaded),
      ('2. Closing', shared.stateMissing),
    ]) {
      final row = find.widgetWithText(ListTile, track);
      await app.reveal(row);
      expect(within(row, find.text(state)), findsOneWidget, reason: track);
    }
    final first = find.widgetWithText(ListTile, '1. Opening');
    await app.reveal(first, up: true);
    expect(within(first, find.textContaining('FLAC 2.0')), findsOneWidget);
    expect(
      within(first, find.textContaining('01 Opening.flac')),
      findsOneWidget,
    );
    expect(find.text(shared.retry), findsNothing);
    expect(music.writes, isEmpty);
  });

  // Scenario 2.
  appTest('browses authors, books, their series, editions and files', (
    app,
  ) async {
    final books = FakeCollection.books(apiKey: key);
    final server = await app.serve(books.call);
    await app.connect('readarr', booksName, server, apiKey: key);
    await app.goTo(strings.navLibrary);
    await app.openTab(strings.tabBooks);

    final tile = app.libraryTile('Ada Quill');
    await app.waitFor(tile);
    expect(within(tile, find.text(shared.statePartial)), findsOneWidget);
    await app.waitForPoster(tile);

    await app.tap(tile);
    await app.waitFor(find.text('An overview of Ada Quill.'));
    await app.waitForPoster(find.byType(CustomScrollView).hitTestable());
    for (final fact in [
      'Standard Quality',
      'Standard Metadata',
      'family',
      '/fake/books/Ada Quill',
    ]) {
      await app.reveal(find.text(fact));
    }
    for (final (book, series, state) in [
      ('Distant Shore', 'Tidewater #2', shared.stateMissing),
      ('Copper Almanac', 'Tidewater #1', shared.stateDownloaded),
    ]) {
      final row = find.widgetWithText(ListTile, book);
      await app.reveal(row);
      expect(within(row, find.text(series)), findsOneWidget, reason: book);
      expect(within(row, find.text(state)), findsOneWidget, reason: book);
      await app.waitForPoster(row);
    }
    expectAsked(server, [
      '/api/v1/mediacover/author/1/poster.jpg',
      '/api/v1/mediacover/book/1/cover.jpg',
    ]);

    await app.tap(find.text('Copper Almanac'));
    await app.waitFor(find.text('An overview of Copper Almanac.'));
    await app.waitForPoster(find.byType(CustomScrollView).hitTestable());
    expect(find.text('Tidewater #1'), findsOneWidget);
    expect(find.text('2011'), findsOneWidget);
    expect(find.text(shared.stateDownloaded), findsOneWidget);
    for (final fact in [
      find.text('/fake/books/Ada Quill/Copper Almanac.epub'),
      find.textContaining('EPUB'),
      find.text('Copper Almanac, first edition'),
      find.textContaining('Hardcover'),
      find.textContaining('321 pages'),
      find.text(readarr.isbn('9780000000011')),
      find.text(readarr.monitoredEdition),
      find.text('Copper Almanac, pocket edition'),
      find.textContaining('Paperback'),
    ]) {
      await app.reveal(fact.first);
    }
    await app.back();

    // One without a file says so.
    await app.tap(find.text('Distant Shore'));
    await app.waitFor(find.text('An overview of Distant Shore.'));
    expect(find.text(shared.stateMissing), findsOneWidget);
    await app.reveal(find.text(readarr.noFiles));
    expect(find.text(shared.retry), findsNothing);
    expect(books.writes, isEmpty);
  });

  // Scenario 3.
  appTest('searches and adds artists, albums, authors and books with the '
      'profiles, folder and monitoring chosen', (app) async {
    final music = FakeCollection.music(apiKey: key);
    final books = FakeCollection.books(apiKey: key);
    final records = await app.serve(music.call);
    final shelf = await app.serve(books.call);
    await app.connect('lidarr', musicName, records, apiKey: key);
    await app.connect('readarr', booksName, shelf, apiKey: key);
    await app.goTo(strings.navHome);
    await app.tap(find.byTooltip(strings.search));
    await app.enterInto(find.byType(TextField), 'night');

    for (final (fake, service, tabs, monitor, monitorId) in [
      (
        music,
        musicName,
        (strings.searchArtists, strings.searchAlbums),
        lidarr.monitorFuture,
        'future',
      ),
      (
        books,
        booksName,
        (strings.searchAuthors, strings.tabBooks),
        readarr.monitorFuture,
        'future',
      ),
    ]) {
      final parentTab = find.widgetWithText(
        Tab,
        strings.searchTabCount(tabs.$1, 2),
      );
      await app.tap(parentTab);

      // The first one, with everything changed and a search asked for.
      await app.openAdd('Night Parade');
      final search = find.widgetWithText(SwitchListTile, strings.addSearchNow);
      expect(app.switchValue(search), isFalse);
      await app.choose(strings.addRootFolder, '${fake.rootPath}-two');
      await app.choose(strings.addQualityProfile, 'High Quality');
      await app.choose(strings.addMetadataProfile, 'Extended Metadata');
      await app.choose(strings.addMonitor, monitor);
      await app.tap(find.widgetWithText(FilterChip, 'travel'));
      await app.tap(search);
      expect(app.switchValue(search), isTrue);
      await app.sendAdd(service);

      Map<String, Object?> added(String name, int id, {required bool search}) =>
          {
            '${fake.parent}Name': name,
            'foreign${fake.parent == 'artist' ? 'Artist' : 'Author'}Id':
                'new-${fake.parent}-$id',
            'rootFolderPath': '${fake.rootPath}-two',
            'qualityProfileId': 2,
            'metadataProfileId': 2,
            'tags': [2],
            'monitored': true,
            'addOptions': {
              'monitor': monitorId,
              fake.music ? 'searchForMissingAlbums' : 'searchForMissingBooks':
                  search,
            },
          };
      await app.expectWrite(
        fake,
        'POST ${fake.parent}',
        body: added('Night Parade', 1, search: true),
      );
      await app.back();

      // The next one has the choices of the last, but the search is off again.
      await app.openAdd('Night Signal');
      expect(app.switchValue(search), isFalse);
      for (final choice in [
        '${fake.rootPath}-two',
        'High Quality',
        'Extended Metadata',
        monitor,
      ]) {
        expect(find.text(choice), findsOneWidget, reason: choice);
      }
      await app.sendAdd(service);
      await app.expectWrite(
        fake,
        'POST ${fake.parent}',
        body: added('Night Signal', 2, search: false),
      );
      await app.back();

      // An album or book, whose artist or author comes with it.
      await app.tap(
        find.widgetWithText(Tab, strings.searchTabCount(tabs.$2, 1)),
      );
      await app.openAdd('Night Chorus');
      expect(
        find.text(
          fake.music
              ? strings.addForNewArtistOnly
              : strings.addForNewAuthorOnly,
        ),
        findsOneWidget,
      );
      await app.choose(strings.addMetadataProfile, 'Standard Metadata');
      // The last add was without a search, which is remembered for these.
      expect(app.switchValue(search), isFalse);
      await app.tap(search);
      if (fake.music) {
        await app.waitFor(find.text(strings.addSearchAfterArtistScan));
      }
      await app.sendAdd(service);
      final album = await app.expectWrite(
        fake,
        'POST ${fake.child}',
        body: {
          'title': 'Night Chorus',
          'monitored': true,
          'addOptions': {
            fake.music ? 'searchForNewAlbum' : 'searchForNewBook': true,
          },
        },
      );
      final owner = album.body![fake.parent]! as Map<String, Object?>;
      expect(owner['rootFolderPath'], '${fake.rootPath}-two');
      expect(owner['qualityProfileId'], 2);
      expect(owner['metadataProfileId'], 1);
      expect(owner['addOptions'], {
        'monitor': monitorId,
        fake.music ? 'searchForMissingAlbums' : 'searchForMissingBooks': false,
      });
      await app.back();
    }
    app.expectNoMoreWrites(music);
    app.expectNoMoreWrites(books);
  });

  // Scenario 4: story 4 without manual import.
  for (final music in [true, false]) {
    final what = music ? 'music' : 'books';

    appTest('watches and fixes the downloads, history and blocklist of $what', (
      app,
    ) async {
      final fake = music
          ? FakeCollection.music(apiKey: key)
          : FakeCollection.books(apiKey: key);
      final name = music ? musicName : booksName;
      final server = await app.serve(fake.call);
      final id = await app.connect(
        music ? 'lidarr' : 'readarr',
        name,
        server,
        apiKey: key,
      );
      await app.goTo(strings.navActivity);

      // Progress, time, quality, client and state, read again while shown.
      final active = find.widgetWithText(ListTile, 'Active.Download');
      await app.waitFor(active);
      for (final fact in [
        strings.queueDownloading,
        '50%',
        '10 min',
        fake.quality,
        'qBittorrent',
      ]) {
        expect(
          within(active, find.textContaining(fact)),
          findsOneWidget,
          reason: fact,
        );
      }
      fake.queue.first['sizeleft'] = 500000000;
      await app.waitFor(within(active, find.textContaining('75%')));

      // The reasons in full.
      await app.tap(find.text('Stuck.Download'));
      for (final reason in [
        'No files found are eligible for import in /fake/downloads',
        'The release was matched by its id, so it needs a manual import',
      ]) {
        await app.waitFor(find.text(reason));
        expect(app.tester.widget<Text>(find.text(reason)).maxLines, isNull);
      }
      await app.back();

      // A delayed one, grabbed at once.
      await app.reveal(app.button(strings.queueGrabNow));
      await app.tap(app.button(strings.queueGrabNow));
      await app.expectWrite(fake, 'POST queue/grab/4');
      await app.waitUntilGone(app.button(strings.queueGrabNow));

      // Removed from the client and blocked, with a replacement searched for.
      await app.reveal(find.text('Failing.Download'));
      await app.tap(find.text('Failing.Download'));
      await app.waitFor(
        find.text('The download is stalled with no connections'),
      );
      await app.tap(app.button(strings.queueRemoveConfirm(1)));
      CheckboxListTile choice(String label) =>
          app.tester.widget(find.widgetWithText(CheckboxListTile, label));
      expect(choice(strings.queueRemoveFromClient).value, isTrue);
      expect(choice(strings.queueBlocklist).value, isFalse);
      expect(find.text(strings.queueSearchReplacement), findsNothing);
      await app.tap(find.text(strings.queueBlocklist));
      expect(choice(strings.queueSearchReplacement).value, isTrue);
      // Nothing is sent before it is confirmed.
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.queueRemoveConfirm(1));
      await app.expectWrite(
        fake,
        'DELETE queue/3',
        query: {
          'removeFromClient': 'true',
          'blocklist': 'true',
          'skipRedownload': 'false',
        },
      );
      await app.waitFor(find.text(strings.queueEntryGone));
      await app.back();

      // Several at once, with the same choices: now the downloads stay in the
      // client, and no replacement is searched for.
      await app.reveal(app.button(strings.queueSelect), up: true);
      await app.tap(app.button(strings.queueSelect));
      for (final title in ['Active.Download', 'Delayed.Release']) {
        await app.reveal(find.text(title));
        await app.tap(find.text(title));
      }
      await app.reveal(app.button(strings.queueRemoveSelected), up: true);
      await app.tap(app.button(strings.queueRemoveSelected));
      await app.tap(find.text(strings.queueRemoveFromClient));
      await app.tap(find.text(strings.queueBlocklist));
      await app.tap(find.text(strings.queueSearchReplacement));
      await app.confirm(strings.queueRemoveConfirm(2));
      await app.expectWrite(
        fake,
        'DELETE queue/bulk',
        query: {
          'removeFromClient': 'false',
          'blocklist': 'true',
          'skipRedownload': 'true',
        },
        body: {
          'ids': [1, 4],
        },
      );
      await app.waitUntilGone(find.text('Active.Download'));

      // The history, newest first.
      await app.openTab(strings.tabHistory);
      final events = [
        ('Cedar.Imported', strings.historyImported),
        ('Cedar.Grabbed', strings.historyGrabbed),
        ('Cedar.Failed', strings.historyFailed),
        ('Cedar.Renamed', strings.historyRenamed),
        ('Cedar.Deleted', strings.historyDeleted),
        ('Cedar.First.Grab', strings.historyGrabbed),
      ];
      String? above;
      for (final (title, label) in events) {
        await app.reveal(find.text(title));
        expect(
          within(find.widgetWithText(ListTile, title), find.text(label)),
          findsOneWidget,
          reason: title,
        );
        if (above != null) {
          expect(
            app.tester.getTopLeft(find.text(above, skipOffstage: false)).dy,
            lessThan(app.tester.getTopLeft(find.text(title)).dy),
            reason: title,
          );
        }
        above = title;
      }
      final grab = within(
        find.byKey(ValueKey((id, 2))),
        app.button(strings.historyMarkFailed),
      );
      await app.reveal(grab, up: true);
      await app.tap(grab);
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.historyMarkFailed);
      await app.expectWrite(fake, 'POST history/failed/2');

      // The history of one album or book.
      await app.goTo(strings.navLibrary);
      await app.openTab(music ? strings.tabMusic : strings.tabBooks);
      await app.tap(app.libraryTile(fake.parentName(1)));
      await app.reveal(find.widgetWithText(ListTile, fake.childName(1)));
      await app.tap(find.widgetWithText(ListTile, fake.childName(1)));
      final all = app.button(
        music ? lidarr.showAllHistory : readarr.showAllHistory,
      );
      await app.waitFor(find.text('An overview of ${fake.childName(1)}.'));
      await app.reveal(all);
      expect(find.text('Cedar.First.Grab'), findsNothing);
      final read = server.requests.length;
      await app.tap(all);
      await app.reveal(find.text('Cedar.First.Grab'));
      expect(
        server.requests
            .skip(read)
            .where((request) => request.path == '/api/v1/history')
            .map((request) => request.query['${fake.child}Id']?.single),
        contains('1'),
      );
      await app.back();
      await app.back();
      await app.back();

      // The blocklist: why, and removal of one and of several.
      await app.goTo(strings.navMore);
      await app.tap(find.widgetWithText(ListTile, strings.moreBlocklist));
      for (final title in ['Blocked.One', 'Blocked.Two', 'Blocked.Three']) {
        await app.waitFor(find.text(title));
        expect(
          find.text(strings.historyReason('Reason of $title')),
          findsOneWidget,
        );
      }
      await app.tap(
        within(
          find.byKey(ValueKey((instanceId: id, id: 1))),
          app.button(strings.blocklistRemoveConfirm(1)),
        ),
      );
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.blocklistRemoveConfirm(1));
      await app.expectWrite(fake, 'DELETE blocklist/1');
      await app.waitUntilGone(find.text('Blocked.One'));
      await app.tap(app.button(strings.queueSelect));
      await app.tap(find.text('Blocked.Two'));
      await app.tap(find.text('Blocked.Three'));
      await app.tap(app.button(strings.queueRemoveSelected));
      await app.confirm(strings.blocklistRemoveConfirm(2));
      await app.expectWrite(
        fake,
        'DELETE blocklist/bulk',
        body: {
          'ids': [2, 3],
        },
      );
      await app.waitFor(find.text(strings.blocklistEmpty));
      app.expectNoMoreWrites(fake);
    });

    appTest('imports $what by hand, without languages and after saying what is '
        'deleted', (app) async {
      final fake = music
          ? FakeCollection.music(apiKey: key)
          : FakeCollection.books(apiKey: key);
      final name = music ? musicName : booksName;
      final server = await app.serve(fake.call);
      await app.connect(
        music ? 'lidarr' : 'readarr',
        name,
        server,
        apiKey: key,
      );
      await app.goTo(strings.navActivity);
      await app.tap(find.text('Stuck.Download'));
      await app.tap(app.button(strings.manualImportOpen));

      // Said before anything can be sent.
      await app.waitFor(
        find.text(
          music
              ? strings.manualImportWarningMusic(name)
              : strings.manualImportWarningBook(name),
        ),
      );
      final extension = music ? 'flac' : 'epub';
      String path(String file) => '/fake/downloads/stuck/$file.$extension';
      Finder of(String file, Finder what) =>
          within(find.byKey(ValueKey(path(file))), what);
      Finder fact(String file, String label) =>
          of(file, find.widgetWithText(ListTile, label));
      void expectNoLanguages() => expect(
        find.text(strings.manualImportLanguages, skipOffstage: false),
        findsNothing,
      );

      // The server's match, with what it would delete.
      await app.reveal(of('matched', find.text(fake.parentName(1))));
      await app.reveal(
        of('matched', find.textContaining(fake.childName(1))).first,
      );
      await app.reveal(
        of(
          'matched',
          music
              ? find.textContaining(
                  strings.manualImportHasFile(
                    strings.manualImportTrack('1', 'Opening'),
                  ),
                )
              : find.text(strings.manualImportBookFiles(1)),
        ),
      );
      expectNoLanguages();

      // Another quality, which the server checks.
      await app.reveal(fact('matched', strings.manualImportQuality));
      await app.tap(fact('matched', strings.manualImportQuality));
      await app.tap(find.text(fake.betterQuality));
      final corrected = await app.expectWrite(fake, 'POST manualimport');
      expectFile(corrected.body, path('matched'), {
        fake.parentId: 1,
        fake.childId: 1,
      });
      expect(qualityOf(corrected.body, 0), 2);
      await app.waitFor(of('matched', find.text(fake.betterQuality)));
      expectNoLanguages();

      // The one the server rejected, which is given an artist or author and an
      // album or book.
      await app.reveal(of('unmatched', find.text('Unknown ${fake.parent}')));
      final unmatched = of(
        'unmatched',
        find.text(strings.manualImportNotMatched),
      );
      await app.reveal(unmatched, up: true);
      await app.tap(unmatched);
      await app.tap(within(find.byType(Dialog), find.text(fake.parentName(1))));
      final matched = await app.expectWrite(fake, 'POST manualimport');
      expectFile(matched.body, path('unmatched'), {fake.parentId: 1});
      final child = music ? 1 : 2;
      final childFact = fact(
        'unmatched',
        music ? strings.manualImportAlbum : strings.manualImportBook,
      );
      await app.reveal(childFact);
      await app.tap(childFact);
      await app.tap(
        within(find.byType(Dialog), find.textContaining(fake.childName(child))),
      );
      final chosen = await app.expectWrite(fake, 'POST manualimport');
      expectFile(chosen.body, path('unmatched'), {
        fake.parentId: 1,
        fake.childId: child,
      });
      if (music) {
        await app.reveal(
          of(
            'unmatched',
            find.textContaining(strings.manualImportTrack('2', 'Closing')),
          ),
        );
      }
      expectNoLanguages();

      // One of three: the others may go with the download.
      final box = find.widgetWithText(CheckboxListTile, 'matched.$extension');
      await app.reveal(box, up: true);
      await app.tap(box);
      final deletes = music
          ? strings.manualImportConsequenceMusic(name)
          : strings.manualImportConsequenceBook(name);
      final folder = music
          ? strings.manualImportConsequenceMusicFolder
          : strings.manualImportConsequenceBookFolder;
      await app.tap(app.button(strings.manualImportAction(1)));
      for (final warning in [
        deletes,
        strings.manualImportConsequenceUnchosen(2),
        folder,
        if (music)
          strings.manualImportHasFile(strings.manualImportTrack('1', 'Opening'))
        else
          strings.manualImportBookFiles(1),
      ]) {
        expect(
          within(find.byType(AlertDialog), find.textContaining(warning)),
          findsOneWidget,
          reason: warning,
        );
      }
      await app.tap(
        within(find.byType(AlertDialog), app.button(shared.cancel)),
      );
      await app.waitUntilGone(find.byType(AlertDialog));
      app.expectNoMoreWrites(fake);

      final other = find.widgetWithText(
        CheckboxListTile,
        'unmatched.$extension',
      );
      await app.reveal(other);
      await app.tap(other);
      await app.tap(app.button(strings.manualImportAction(2)));
      for (final warning in [
        deletes,
        strings.manualImportConsequenceUnchosen(1),
        folder,
      ]) {
        expect(
          within(find.byType(AlertDialog), find.textContaining(warning)),
          findsOneWidget,
          reason: warning,
        );
      }
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.manualImportAction(2));
      final sent = await app.expectWrite(
        fake,
        'POST command',
        body: {'name': 'ManualImport'},
      );
      expectFile(sent.body, path('matched'), {
        fake.parentId: 1,
        fake.childId: 1,
        if (music) ...{
          'albumReleaseId': 10,
          'trackIds': [11],
        } else
          'foreignEditionId': 'edition-1',
      });
      expectFile(sent.body, path('unmatched'), {
        fake.parentId: 1,
        fake.childId: child,
        if (music) ...{
          'albumReleaseId': 10,
          'trackIds': [12],
        } else
          'foreignEditionId': 'edition-2',
      });
      final files = sent.body!['files']! as List<Object?>;
      expect(files, hasLength(2));
      // No language is corrected, asked for or sent.
      for (final file in files.cast<Map<String, Object?>>()) {
        expect(file, isNot(contains('languages')));
      }
      expect(
        server.requests.map((request) => request.path),
        isNot(contains('/api/v1/language')),
      );
      await app.reveal(
        find.text(strings.manualImportSucceeded(name)),
        up: true,
      );
      app.expectNoMoreWrites(fake);
    });

    // Scenario 4: story 5.
    appTest('manages $what: monitoring, searches, releases, editing and '
        'deleting', (app) async {
      final fake = music
          ? FakeCollection.music(apiKey: key)
          : FakeCollection.books(apiKey: key);
      final name = music ? musicName : booksName;
      final server = await app.serve(fake.call);
      await app.connect(
        music ? 'lidarr' : 'readarr',
        name,
        server,
        apiKey: key,
      );
      await app.goTo(strings.navLibrary);
      await app.openTab(music ? strings.tabMusic : strings.tabBooks);
      final parent = fake.parentName(1);
      final child = fake.childName(1);
      final automatic = app.button(
        music ? lidarr.automaticSearch : readarr.automaticSearch,
      );
      final more = find.byTooltip(
        music ? lidarr.moreActions : readarr.moreActions,
      );
      await app.tap(app.libraryTile(parent));
      await app.waitFor(find.text('An overview of $parent.'));

      // Monitoring, which returns when the server refuses it.
      final monitor = find.byType(SwitchListTile);
      await app.tap(monitor);
      await app.expectWrite(
        fake,
        'PUT ${fake.parent}/1',
        body: {'monitored': false, 'discogsNote': 'kept'},
      );
      await app.waitUntil(
        () => !app.switchValue(monitor),
        reason: 'monitoring off',
      );
      fake.refuseNext = 'Not allowed here';
      await app.tap(monitor);
      await app.expectWrite(
        fake,
        'PUT ${fake.parent}/1',
        body: {'monitored': true},
      );
      await app.waitFor(find.textContaining('Not allowed here'));
      await app.waitUntil(
        () => !app.switchValue(monitor),
        reason: 'monitoring still off',
      );
      // A failure stays until closed, and later messages wait behind it.
      await app.tap(find.byTooltip('Close'));
      await app.waitUntilGone(find.textContaining('Not allowed here'));

      // Search, refresh and rescan, followed to their end.
      await app.tap(automatic);
      await app.expectWrite(
        fake,
        'POST command',
        body: {
          'name': music ? 'ArtistSearch' : 'AuthorSearch',
          fake.parentId: 1,
        },
      );
      await app.waitFor(find.text(shared.taskSucceeded(shared.taskSearch)));
      await app.tap(more);
      await app.tap(
        find.text(music ? lidarr.refreshMetadata : readarr.refreshMetadata),
      );
      await app.expectWrite(
        fake,
        'POST command',
        body: music
            ? {
                'name': 'RefreshArtist',
                'artistIds': [1],
              }
            : {'name': 'RefreshAuthor', 'authorId': 1},
      );
      await app.waitFor(find.text(shared.taskSucceeded(shared.taskRefresh)));
      await app.tap(more);
      await app.tap(
        find.text(music ? lidarr.rescanFiles : readarr.rescanFiles),
      );
      await app.expectWrite(
        fake,
        'POST command',
        body: {
          'name': 'RescanFolders',
          'folders': ['${fake.rootPath}/$parent'],
          '${fake.parent}Ids': [1],
        },
      );
      await app.waitFor(find.text(shared.taskSucceeded(shared.taskRescan)));

      // Editing keeps what was changed elsewhere meanwhile.
      await app.tap(more);
      await app.tap(find.text(music ? lidarr.editArtist : readarr.editAuthor));
      await app.waitFor(find.text(strings.editTitle(parent)));
      await app.choose(strings.addQualityProfile, 'High Quality');
      await app.choose(strings.addMetadataProfile, 'Extended Metadata');
      await app.tap(find.widgetWithText(FilterChip, 'travel'));
      fake.parentRecord(1)['discogsNote'] = 'changed elsewhere';
      await app.tap(app.button(strings.editSave));
      final edit = await app.expectWrite(
        fake,
        'PUT ${fake.parent}/1',
        body: {
          'qualityProfileId': 2,
          'metadataProfileId': 2,
          'monitored': false,
          'discogsNote': 'changed elsewhere',
        },
      );
      expect(edit.body!['tags'], unorderedEquals([1, 2]));
      await app.waitFor(find.text(strings.editAccepted(name, parent)));
      await app.waitFor(find.text('Extended Metadata'));

      // A monitoring option.
      await app.tap(more);
      await app.tap(find.text(music ? lidarr.editArtist : readarr.editAuthor));
      await app.choose(
        strings.editMonitorOption,
        music ? lidarr.monitorMissing : readarr.monitorMissing,
      );
      await app.tap(app.button(strings.editApplyMonitorOption));
      await app.expectWrite(
        fake,
        music ? 'POST albumstudio' : 'POST bookshelf',
        body: {
          music ? 'artist' : 'authors': [
            {'id': 1},
          ],
          'monitoringOptions': {'monitor': 'missing'},
        },
      );
      await app.waitFor(find.text(strings.editMonitorOptionAccepted(name)));
      await app.tap(find.byTooltip('Close'));
      await app.waitUntilGone(find.text(strings.editTitle(parent)));

      // The album or book: monitoring, search and refresh, but no rescan.
      await app.reveal(find.widgetWithText(ListTile, child));
      await app.tap(find.widgetWithText(ListTile, child));
      await app.waitFor(find.text('An overview of $child.'));
      await app.tap(monitor);
      await app.expectWrite(
        fake,
        'PUT ${fake.child}/monitor',
        body: {
          '${fake.child}Ids': [1],
          'monitored': false,
        },
      );
      await app.waitUntil(
        () => !app.switchValue(monitor),
        reason: 'monitoring off',
      );
      await app.tap(automatic);
      await app.expectWrite(
        fake,
        'POST command',
        body: {
          'name': music ? 'AlbumSearch' : 'BookSearch',
          '${fake.child}Ids': [1],
        },
      );
      await app.waitFor(find.text(shared.taskSucceeded(shared.taskSearch)));
      await app.tap(more);
      expect(
        find.text(music ? lidarr.rescanFiles : readarr.rescanFiles),
        findsNothing,
      );
      await app.tap(
        find.text(music ? lidarr.refreshMetadata : readarr.refreshMetadata),
      );
      await app.expectWrite(
        fake,
        'POST command',
        body: {'name': music ? 'RefreshAlbum' : 'RefreshBook', fake.childId: 1},
      );

      // Interactive search: the releases, sorted and filtered.
      await app.tap(
        app.button(
          music ? lidarr.interactiveSearch : readarr.interactiveSearch,
        ),
      );
      Finder release(String title) => find.widgetWithText(ReleaseRow, title);
      final good = release('Good.Release');
      final poor = release('Poor.Release');
      await app.waitFor(good);
      for (final fact in [
        shared.releaseIndexer('Fake Indexer'),
        shared.releaseSize('476.8 MiB'),
        shared.releaseQuality(fake.quality),
        shared.releaseLanguages('English'),
        shared.releaseSeeders(12),
        shared.releaseLeechers(3),
        shared.releaseScore(10),
      ]) {
        expect(within(good, find.text(fact)), findsOneWidget, reason: fact);
      }
      expect(within(good, find.textContaining('Age: ')), findsOneWidget);
      await app.reveal(poor);
      for (final reason in ['Not enough free space', 'Quality is not wanted']) {
        expect(within(poor, find.text(reason)), findsOneWidget);
      }
      double top(Finder finder) => app.tester.getTopLeft(finder).dy;
      await app.reveal(good, up: true);
      await app.tap(find.byTooltip(shared.releaseSortTooltip));
      // The words of the entry take no taps themselves.
      await app.tap(
        find.ancestor(
          of: find.text(shared.releaseSortSize),
          matching: find.byWidgetPredicate(
            (widget) => widget is CheckedPopupMenuItem,
          ),
        ),
      );
      // The largest first.
      await app.waitUntil(
        () => top(poor) < top(good),
        reason: 'the releases by size',
      );
      await app.enterInto(find.byType(TextField), 'other indexer');
      await app.waitUntilGone(good);
      expect(poor, findsOneWidget);
      await app.enterInto(find.byType(TextField), '');
      await app.waitFor(good);

      // A rejected one takes a confirmation that repeats why.
      final grab = within(poor, app.button(shared.releaseGrab));
      await app.reveal(grab);
      await app.tap(grab);
      for (final reason in ['Not enough free space', 'Quality is not wanted']) {
        expect(
          within(find.byType(AlertDialog), find.textContaining(reason)),
          findsOneWidget,
        );
      }
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.releaseConfirmButton);
      await app.expectWrite(
        fake,
        'POST release',
        body: {'guid': 'poor', 'indexerId': 2},
      );
      await app.back();

      // A file of it.
      final deleteFile = music
          ? lidarr.deleteFileOf('Opening')
          : readarr.deleteFileOf('Copper Almanac.epub');
      await app.reveal(find.byTooltip(deleteFile));
      await app.tap(find.byTooltip(deleteFile));
      app.expectNoMoreWrites(fake);
      await app.confirm(music ? lidarr.deleteFile : readarr.deleteFile);
      await app.expectWrite(fake, 'DELETE ${fake.fileResource}/1');
      await app.waitUntilGone(find.byTooltip(deleteFile));

      // Deleting: the item is named and both choices start off.
      bool chosen(String label) => app.tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, label),
          )
          .value!;
      Future<void> openDelete(String label, String title) async {
        await app.tap(more);
        await app.tap(find.text(label));
        await app.waitFor(
          within(find.byType(AlertDialog), find.textContaining(title)),
        );
        await app.waitFor(find.text(strings.deleteFiles));
        expect(chosen(strings.deleteFiles), isFalse);
        expect(chosen(strings.deleteExclude), isFalse);
      }

      // The files are kept.
      await openDelete(music ? lidarr.deleteAlbum : readarr.deleteBook, child);
      await app.tap(find.text(strings.deleteExclude));
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.deleteConfirm(fake.child));
      await app.expectWrite(
        fake,
        'DELETE ${fake.child}/1',
        query: {'deleteFiles': 'false', 'addImportListExclusion': 'true'},
      );
      await app.waitFor(find.text(shared.itemGone));
      await app.back();
      await app.waitUntilGone(find.widgetWithText(ListTile, child));
      await app.back();

      // Several artists or authors at once.
      await app.tap(find.byTooltip(strings.selectionStart));
      await app.tap(app.libraryTile(parent));
      await app.tap(app.libraryTile(fake.parentName(2)));
      Future<void> editBoth() async {
        await app.tap(app.button(strings.selectionEdit));
        await app.choose(
          strings.libraryFilterMonitoring,
          strings.bulkUnmonitor,
        );
        await app.choose(strings.addQualityProfile, 'Standard Quality');
        await app.choose(strings.addTags, strings.bulkAddTags);
        await app.tap(find.widgetWithText(FilterChip, 'travel'));
        await app.tap(app.button(strings.bulkReview));
        app.expectNoMoreWrites(fake);
        await app.confirm(strings.bulkConfirm(2));
        final bulk = await app.expectWrite(
          fake,
          'PUT ${fake.parent}/editor',
          body: {
            'monitored': false,
            'qualityProfileId': 1,
            'tags': [2],
            'applyTags': 'add',
          },
        );
        expect(bulk.body!['${fake.parent}Ids'], unorderedEquals([1, 2]));
      }

      // A refusal lists what was not changed, which stays selected.
      fake.refuseNext = 'Nothing may change now';
      await editBoth();
      await app.waitFor(find.text(strings.bulkFailedTitle(2)));
      for (final title in fake.parentNames) {
        expect(
          within(find.byType(AlertDialog), find.textContaining(title)),
          findsOneWidget,
        );
      }
      await app.tap(
        within(
          find.byType(AlertDialog),
          find.widgetWithText(TextButton, 'Close'),
        ),
      );
      await app.waitUntilGone(find.byType(AlertDialog));
      await editBoth();
      await app.waitFor(find.text(strings.bulkAccepted(name, 2)));

      await app.tap(app.libraryTile(parent));
      await openDelete(
        music ? lidarr.deleteArtist : readarr.deleteAuthor,
        parent,
      );
      await app.tap(find.text(strings.deleteFiles));
      await app.confirm(strings.deleteConfirm(fake.parent));
      await app.expectWrite(
        fake,
        'DELETE ${fake.parent}/1',
        query: {'deleteFiles': 'true', 'addImportListExclusion': 'false'},
      );
      await app.waitFor(find.text(shared.itemGone));
      await app.back();
      await app.waitUntilGone(app.libraryTile(parent));
      app.expectNoMoreWrites(fake);
    });
  }

  // Scenario 4: story 6.
  appTest('shows music and books in the calendar and what was downloaded, and '
      'searches what is wanted', (app) async {
    final music = FakeCollection.music(apiKey: key);
    final books = FakeCollection.books(apiKey: key);
    // Beside the import of child 1 a moment ago: one at the first instant of
    // today, and one in the last second of yesterday.
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);
    for (final fake in [music, books]) {
      fake
        ..imported(2, midnight)
        ..imported(3, midnight.subtract(const Duration(seconds: 1)));
    }
    final records = await app.serve(music.call);
    final shelf = await app.serve(books.call);
    await app.connect('lidarr', musicName, records, apiKey: key);
    await app.connect('readarr', booksName, shelf, apiKey: key);
    final album = find.text(music.fullName(3));
    final book = find.text(books.fullName(3));

    await app.goTo(strings.navMore);
    await app.tap(find.widgetWithText(ListTile, strings.moreCalendar));
    await app.waitFor(album);
    await app.waitFor(book);
    // One service at a time.
    final filter = find.widgetWithText(FilterChip, booksName);
    await app.tap(filter);
    await app.waitUntilGone(book);
    expect(album, findsOneWidget);
    await app.tap(filter);
    await app.waitFor(book);

    await app.openTab(strings.calendarTabMonth);
    await app.waitFor(find.byTooltip(strings.calendarGoToToday));
    await app.reveal(album);
    await app.reveal(book);

    // What was imported today, newest first, each with its time and quality.
    await app.openTab(strings.calendarTabDownloaded);
    Finder download(FakeCollection fake, int id) =>
        find.widgetWithText(ListTile, fake.fullName(id));
    Future<void> expectDownloads(List<int> ids) async {
      for (final fake in [music, books]) {
        for (final id in [1, 2, 3]) {
          if (!ids.contains(id)) {
            await app.waitUntilGone(download(fake, id));
            continue;
          }
          final row = download(fake, id);
          await app.waitFor(row);
          expect(
            within(row, find.textContaining(fake.quality)),
            findsOneWidget,
          );
          expect(
            within(row, find.textContaining(RegExp(r'\d{1,2}:\d{2}'))),
            findsOneWidget,
          );
        }
      }
    }

    await app.waitFor(find.text(strings.calendarDownloadedToday));
    await expectDownloads([1, 2]);
    // Of both services together, those of a moment ago are above those of
    // midnight, though the servers give them in the other order.
    double top(FakeCollection fake, int id) =>
        app.tester.getTopLeft(download(fake, id)).dy;
    for (final newer in [music, books]) {
      for (final older in [music, books]) {
        expect(top(newer, 1), lessThan(top(older, 2)));
      }
    }

    // The day before.
    await app.tap(find.byTooltip(strings.calendarPreviousDay));
    await app.waitFor(find.text(strings.calendarDownloadedYesterday));
    await expectDownloads([3]);
    await app.tap(find.byTooltip(strings.calendarNextDay));
    await app.waitFor(find.text(strings.calendarDownloadedToday));
    await expectDownloads([1, 2]);

    // Each opens its item.
    for (final fake in [music, books]) {
      await app.tap(download(fake, 1));
      await app.waitFor(find.text('An overview of ${fake.childName(1)}.'));
      await app.back();
    }

    await app.goTo(strings.navMore);
    await app.tap(find.widgetWithText(ListTile, strings.moreWanted));
    for (final (fake, command) in [
      (music, 'AlbumSearch'),
      (books, 'BookSearch'),
    ]) {
      final name = fake.music ? musicName : booksName;
      Map<String, Object?> search(List<int> ids) => {
        'name': command,
        '${fake.child}Ids': ids,
      };
      // One.
      final one = find.byTooltip(strings.wantedSearchItem(fake.fullName(2)));
      await app.reveal(one);
      await app.tap(one);
      await app.expectWrite(fake, 'POST command', body: search([2]));

      // Several, after saying how many.
      await app.reveal(app.button(strings.wantedSelect), up: true);
      await app.tap(app.button(strings.wantedSelect));
      for (final id in [2, 3]) {
        final box = find.widgetWithText(CheckboxListTile, fake.childName(id));
        await app.reveal(box);
        await app.tap(box);
      }
      await app.reveal(app.button(strings.wantedSearchSelected), up: true);
      await app.tap(app.button(strings.wantedSearchSelected));
      expect(find.text(strings.wantedSearchSelectedTitle(2)), findsOneWidget);
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.wantedSearchConfirm(2));
      await app.expectWrite(fake, 'POST command', body: search([2, 3]));

      // All of one service. The buttons look alike; each is named for it.
      final own = find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.semanticsLabel == strings.wantedSearchAllOf(name),
      );
      await app.reveal(own, up: fake.music);
      await app.tap(own);
      await app.waitFor(find.text(strings.wantedItemsOn(6, name)));
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.wantedSearchConfirm(6));
      await app.expectWrite(
        fake,
        'POST command',
        body: search([2, 3, 4, 5, 6, 7]),
      );
    }

    // Below the cutoff.
    await app.openTab(strings.wantedTabCutoff);
    for (final (fake, command) in [
      (music, 'AlbumSearch'),
      (books, 'BookSearch'),
    ]) {
      final one = find.byTooltip(strings.wantedSearchItem(fake.fullName(1)));
      await app.reveal(one);
      await app.tap(one);
      await app.expectWrite(
        fake,
        'POST command',
        body: {
          'name': command,
          '${fake.child}Ids': [1],
        },
      );
      app.expectNoMoreWrites(fake);
    }
  });
}

/// [what] inside [outer].
Finder within(Finder outer, Finder what) =>
    find.descendant(of: outer, matching: what);

/// Expects [server] to have been asked for each of [paths].
void expectAsked(FakeServer server, List<String> paths) =>
    expect(server.requests.map((request) => request.path), containsAll(paths));

/// Expects the files sent in [body] to have one at [path] with [fields].
void expectFile(
  Map<String, Object?>? body,
  String path,
  Map<String, Object?> fields,
) {
  final file = (body!['files']! as List<Object?>)
      .cast<Map<String, Object?>>()
      .singleWhere((file) => file['path'] == path);
  for (final MapEntry(:key, :value) in fields.entries) {
    expect(file[key], value, reason: '$path: $key');
  }
}

/// The id of the quality of the file [index] sent in [body].
Object? qualityOf(Map<String, Object?>? body, int index) =>
    switch ((body!['files']! as List<Object?>)[index]) {
      {'quality': {'quality': {'id': final Object id}}} => id,
      _ => null,
    };

/// How many changes of each server the test has looked at.
final _seen = Expando<int>();

extension on AppHarness {
  /// The poster or row of [title] in the library.
  Finder libraryTile(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byWidgetPredicate(
      (widget) => widget is LibraryGridTile || widget is LibraryListTile,
    ),
  );

  bool switchValue(Finder finder) =>
      tester.widget<SwitchListTile>(finder).value;

  /// Chooses [item] in the choice labelled [label].
  Future<void> choose(String label, String item) async {
    await tap(
      find.descendant(
        of: find.widgetWithText(InputDecorator, label),
        matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
      ),
    );
    // In the menu, which is over the one the button shows.
    await tap(find.text(item).last);
  }

  /// From the search results, the add sheet of [title].
  Future<void> openAdd(String title) async {
    await tap(find.text(title));
    await tap(button(strings.addItem));
    await waitFor(find.text(strings.addSheetTitle(title)));
    await waitFor(find.widgetWithText(SwitchListTile, strings.addSearchNow));
  }

  Future<void> sendAdd(String service) =>
      tap(button(strings.addToService(service)));

  /// Presses the button [label] of the dialog on top, scrolled to its end.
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

  /// Waits for the next change [fake] receives, which is [line] with [query]
  /// and, among its fields, those of [body].
  Future<Write> expectWrite(
    FakeCollection fake,
    String line, {
    Map<String, String>? query,
    Map<String, Object?> body = const {},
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
    if (query != null) expect(sent.query, query, reason: line);
    for (final MapEntry(:key, :value) in body.entries) {
      expect(sent.body?[key], value, reason: '$line: $key');
    }
    await settle();
    return sent;
  }

  /// Expects nothing to have been sent that was not looked at.
  void expectNoMoreWrites(FakeCollection fake) => expect(
    fake.writes.skip(_seen[fake] ?? 0).map((write) => write.line),
    isEmpty,
  );
}
