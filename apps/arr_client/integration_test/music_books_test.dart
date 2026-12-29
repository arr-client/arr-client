library;

import 'package:arr_client/features/library/library_tiles.dart';
import 'package:core/core.dart';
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

const musicName = 'Records';
const booksName = 'Shelf';

Finder trackRow(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(Column)).first;

Future<void> showBooksAsRows(AppHarness app) async {
  final toggle = find.byKey(const ValueKey('books-layout-toggle'));
  await app.waitFor(find.byType(CustomScrollView).hitTestable());
  if (toggle.hitTestable().evaluate().isEmpty) {
    try {
      await app.reveal(toggle, up: true);
    } on StateError {
      await app.reveal(toggle);
    }
  }
  if (find.text(readarr.booksShowCovers).evaluate().isNotEmpty) return;
  await app.tap(toggle);
  await app.waitFor(find.text(readarr.booksShowCovers));
}

late LidarrLocalizations lidarr;
late ReadarrLocalizations readarr;
final shared = lookupUiLocalizations(const Locale('en'));

void main() {
  setUpAll(() async {
    lidarr = await LidarrLocalizations.delegate.load(const Locale('en'));
    readarr = await ReadarrLocalizations.delegate.load(const Locale('en'));
  });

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
    await app.waitForPoster(find.byType(CustomScrollView).hitTestable());
    await app.albumsAsRows();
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
    await app.reveal(find.text('An overview of Amber Choir.'));
    for (final fact in [
      'Standard Quality',
      'Standard Metadata',
      'family',
      '/fake/music/Amber Choir',
    ]) {
      await app.reveal(find.text(fact).first);
    }
    expectAsked(server, [
      '/api/v1/mediacover/artist/1/poster.jpg',
      '/api/v1/mediacover/album/1/cover.jpg',
    ]);

    await app.reveal(find.text('Cedar Songs'), up: true);
    await app.tap(find.text('Cedar Songs'));
    await app.waitFor(find.text('1. Opening'));
    await app.waitForPoster(find.byType(CustomScrollView).hitTestable());
    expect(
      find.textContaining('${lidarr.oneAlbum}${lidarr.separator}'),
      findsOneWidget,
    );
    for (final (track, state) in [
      ('1. Opening', ItemState.downloaded),
      ('2. Closing', ItemState.missing),
    ]) {
      await app.reveal(find.text(track));
      expect(
        within(trackRow(track), find.byIcon(state.stateIcon)),
        findsOneWidget,
        reason: track,
      );
    }
    await app.reveal(find.text('1. Opening'), up: true);
    final first = trackRow('1. Opening');
    expect(find.text(lidarr.changeQuality), findsNothing);
    await app.tap(find.text('1. Opening'));
    await app.reveal(within(first, find.textContaining('01 Opening.flac')));
    expect(within(first, find.text('FLAC')), findsNWidgets(2));
    expect(within(first, find.text('2.0')), findsOneWidget);
    await app.reveal(find.text(lidarr.releaseDateFact));
    expect(find.textContaining('March 4, 2011'), findsOneWidget);
    expect(find.text(shared.retry), findsNothing);
    expect(music.writes, isEmpty);
  });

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
    await app.waitFor(find.text(readarr.authorSearchMissing));
    await app.waitForPoster(find.byType(CustomScrollView).hitTestable());
    await showBooksAsRows(app);
    for (final (book, series, state) in [
      ('Distant Shore', 'Tidewater #2', shared.stateMissing),
      ('Copper Almanac', 'Tidewater #1', shared.stateDownloaded),
    ]) {
      final row = find.widgetWithText(Card, book);
      await app.reveal(row);
      expect(within(row, find.text(series)), findsOneWidget, reason: book);
      expect(within(row, find.text(state)), findsOneWidget, reason: book);
      await app.waitForPoster(row);
    }
    await app.reveal(find.text('An overview of Ada Quill.'));
    for (final fact in [
      'Standard Quality',
      'Standard Metadata',
      'family',
      '/fake/books/Ada Quill',
    ]) {
      await app.reveal(find.text(fact));
    }
    expectAsked(server, [
      '/api/v1/mediacover/author/1/poster.jpg',
      '/api/v1/mediacover/book/1/cover.jpg',
    ]);

    await app.reveal(find.text('Copper Almanac'), up: true);
    await app.tap(find.text('Copper Almanac'));
    await app.waitFor(find.byIcon(Icons.person_outline));
    await app.waitForPoster(find.byType(CustomScrollView).hitTestable());
    expect(find.textContaining('2011'), findsWidgets);
    expect(find.text(shared.stateDownloaded), findsWidgets);
    await app.reveal(find.text('Tidewater'));
    final strip = find.byType(ListView);
    expect(find.text('Book 1 of 2'), findsOneWidget);
    expect(within(strip, find.text('Distant Shore')), findsOneWidget);
    expect(within(strip, find.text('This book')), findsOneWidget);
    expect(within(strip, find.text(shared.stateDownloaded)), findsOneWidget);
    for (final fact in [
      find.text('Tidewater #1'),
      find.text('/fake/books/Ada Quill/Copper Almanac.epub'),
      find.text('EPUB'),
      find.text('Copper Almanac, first edition'),
      find.textContaining('Hardcover'),
      find.textContaining('321 pages'),
      find.text(readarr.isbn('9780000000011')),
      find.text(readarr.monitoredEdition),
      find.text('Copper Almanac, pocket edition'),
      find.textContaining('Paperback'),
    ]) {
      await app.reveal(fact);
    }
    await app.back();

    await app.reveal(find.text('Distant Shore'), up: true);
    await app.tap(find.text('Distant Shore'));
    await app.waitFor(find.byIcon(Icons.person_outline));
    expect(find.text(shared.stateMissing), findsWidgets);
    await app.reveal(find.text('Tidewater'));
    expect(
      within(find.byType(ListView), find.text('Copper Almanac')),
      findsOneWidget,
    );
    await app.reveal(find.text(readarr.noFiles));
    expect(find.text(shared.retry), findsNothing);
    expect(books.writes, isEmpty);
  });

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
            'monitorNewItems': 'all',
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
            fake.music ? 'searchForNewAlbum' : 'searchForNewBook': !fake.music,
          },
        },
      );
      final owner = album.body![fake.parent]! as Map<String, Object?>;
      expect(owner['rootFolderPath'], '${fake.rootPath}-two');
      expect(owner['qualityProfileId'], 2);
      expect(owner['metadataProfileId'], 1);
      expect(owner['addOptions'], {
        'monitor': fake.music ? 'future' : monitorId,
        fake.music ? 'searchForMissingAlbums' : 'searchForMissingBooks':
            fake.music,
        fake.music ? 'albumsToMonitor' : 'booksToMonitor': [
          'new-${fake.child}-1',
        ],
      });
      await app.back();
    }
    app.expectNoMoreWrites(music);
    app.expectNoMoreWrites(books);
  });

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

      final active = find.widgetWithText(ListTile, 'Active.Download');
      await app.waitFor(active);
      expect(
        within(active, find.text(strings.queueGlanceReadyIn('10 min'))),
        findsOneWidget,
      );
      expect(within(active, app.barAt(0.5)), findsOneWidget);
      for (final left in [fake.quality, 'qBittorrent', '50%']) {
        expect(
          within(active, find.textContaining(left)),
          findsNothing,
          reason: left,
        );
      }
      fake.queue.first['sizeleft'] = 500000000;
      await app.waitFor(within(active, app.barAt(0.75)));

      await app.tap(find.text('Active.Download'));
      for (final kept in [fake.quality, 'qBittorrent']) {
        await app.waitFor(find.textContaining(kept));
      }
      await app.back();

      await app.tap(find.text('Stuck.Download'));
      for (final reason in [
        'No files found are eligible for import in /fake/downloads',
        'The release was matched by its id, so it needs a manual import',
      ]) {
        await app.waitFor(find.text(reason));
        expect(app.tester.widget<Text>(find.text(reason)).maxLines, isNull);
      }
      await app.back();

      await app.reveal(app.button(strings.queueGrabNow));
      await app.tap(app.button(strings.queueGrabNow));
      await app.expectWrite(fake, 'POST queue/grab/4');
      await app.waitUntilGone(app.button(strings.queueGrabNow));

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

      await app.chooseFromMore(strings.queueSelect);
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

      await app.goTo(strings.navLibrary);
      await app.openTab(music ? strings.tabMusic : strings.tabBooks);
      await app.tap(app.libraryTile(fake.parentName(1)));
      if (music) {
        await app.albumsAsRows();
      } else {
        await showBooksAsRows(app);
      }
      await app.reveal(find.widgetWithText(ListTile, fake.childName(1)));
      await app.tap(find.widgetWithText(ListTile, fake.childName(1)));
      final all = app.button(
        music ? lidarr.showAllHistory : readarr.showAllHistory,
      );
      await app.waitFor(
        fake.music
            ? find.text('1. Opening')
            : find.byIcon(Icons.person_outline),
      );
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
      final artistSearch = music
          ? app.button(lidarr.searchMissingAlbums)
          : app.button(readarr.authorSearchMissing);
      final monitor = find.byType(SwitchListTile);
      if (music) {
        await app.albumsAsRows();
      } else {
        await app.waitFor(artistSearch);
      }
      await app.reveal(monitor);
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
      await app.tap(find.byTooltip('Close'));
      await app.waitUntilGone(find.textContaining('Not allowed here'));

      await app.reveal(artistSearch, up: true);
      await app.tap(artistSearch);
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

      await app.tap(more);
      await app.tap(find.text(music ? lidarr.editArtist : readarr.editAuthor));
      await app.waitFor(find.text(strings.editTitle(parent)));
      await app.choose(strings.addQualityProfile, 'High Quality');
      await app.choose(strings.addMetadataProfile, 'Extended Metadata');
      await app.tap(find.widgetWithText(FilterChip, 'travel'));
      fake.parentRecord(1)['discogsNote'] = 'changed elsewhere';
      await app.tap(app.button(strings.editSave));
      if (music) {
        await app.waitFor(find.text(strings.editMetadataTitle));
        await app.tap(app.button(strings.editMetadataConfirm));
      }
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
      await app.reveal(find.text('Extended Metadata'));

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
            {'id': 1, if (music) 'monitored': true},
          ],
          'monitoringOptions': {'monitor': 'missing'},
        },
      );
      await app.waitFor(find.text(strings.editMonitorOptionAccepted(name)));
      await app.tap(find.byTooltip('Close'));
      await app.waitUntilGone(find.text(strings.editTitle(parent)));

      if (!music) await showBooksAsRows(app);
      await app.reveal(find.widgetWithText(ListTile, child), up: true);
      await app.tap(find.widgetWithText(ListTile, child));
      await app.waitFor(
        music ? find.text('1. Opening') : find.byIcon(Icons.person_outline),
      );
      await app.reveal(monitor);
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
      final searchAlbum = music
          ? app.button(lidarr.albumSearchForIt)
          : automatic;
      if (music) await app.reveal(searchAlbum, up: true);
      await app.tap(searchAlbum);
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

      final interactive = app.button(
        music ? lidarr.interactiveSearch : readarr.interactiveSearch,
      );
      await app.reveal(interactive);
      await app.tap(interactive);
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
      await app.tap(
        find.ancestor(
          of: find.text(shared.releaseSortSize),
          matching: find.byWidgetPredicate(
            (widget) => widget is CheckedPopupMenuItem,
          ),
        ),
      );
      await app.waitUntil(
        () => top(poor) < top(good),
        reason: 'the releases by size',
      );
      await app.enterInto(find.byType(TextField), 'other indexer');
      await app.waitUntilGone(good);
      expect(poor, findsOneWidget);
      await app.enterInto(find.byType(TextField), '');
      await app.waitFor(good);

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

      final deleteFile = music
          ? lidarr.deleteFileOf('Opening')
          : readarr.deleteFileOf('Copper Almanac.epub');
      if (music) {
        await app.reveal(find.text('1. Opening'), up: true);
        await app.tap(find.text('1. Opening'));
      }
      await app.reveal(find.byTooltip(deleteFile));
      await app.tap(find.byTooltip(deleteFile));
      app.expectNoMoreWrites(fake);
      await app.confirm(music ? lidarr.deleteFile : readarr.deleteFile);
      await app.expectWrite(fake, 'DELETE ${fake.fileResource}/1');
      await app.waitUntilGone(find.byTooltip(deleteFile));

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

      await openDelete(music ? lidarr.deleteAlbum : readarr.deleteBook, child);
      await app.tap(find.text(strings.deleteExclude));
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.deleteConfirm(fake.child));
      await app.expectWrite(
        fake,
        'DELETE ${fake.child}/1',
        query: {'deleteFiles': 'false', 'addImportListExclusion': 'true'},
      );
      await app.waitUntilGone(find.widgetWithText(ListTile, child));
      await app.back();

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
      await app.waitUntilGone(app.libraryTile(parent));
      app.expectNoMoreWrites(fake);
    });
  }

  appTest('shows music and books in the calendar and what was downloaded, and '
      'searches what is wanted', (app) async {
    final music = FakeCollection.music(apiKey: key);
    final books = FakeCollection.books(apiKey: key);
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
    double top(FakeCollection fake, int id) =>
        app.tester.getTopLeft(download(fake, id)).dy;
    for (final newer in [music, books]) {
      for (final older in [music, books]) {
        expect(top(newer, 1), lessThan(top(older, 2)));
      }
    }

    await app.tap(find.byTooltip(strings.calendarPreviousDay));
    await app.waitFor(find.text(strings.calendarDownloadedYesterday));
    await expectDownloads([3]);
    await app.tap(find.byTooltip(strings.calendarNextDay));
    await app.waitFor(find.text(strings.calendarDownloadedToday));
    await expectDownloads([1, 2]);

    for (final fake in [music, books]) {
      await app.tap(download(fake, 1));
      await app.waitFor(
        fake.music
            ? find.text('1. Opening')
            : find.byIcon(Icons.person_outline),
      );
      await app.back();
    }

    await app.goTo(strings.navMore);
    await app.tap(find.widgetWithText(ListTile, strings.moreWanted));
    await app.waitFor(find.byTooltip(strings.wantedMoreOptions));
    await app.showWantedAsList();
    for (final (fake, command) in [
      (music, 'AlbumSearch'),
      (books, 'BookSearch'),
    ]) {
      Map<String, Object?> search(List<int> ids) => {
        'name': command,
        '${fake.child}Ids': ids,
      };
      final one = find.byTooltip(strings.wantedSearchItem(fake.fullName(2)));
      await app.reveal(one);
      await app.tap(one);
      await app.expectWrite(fake, 'POST command', body: search([2]));

      await app.startSelectingWanted();
      for (final id in [2, 3]) {
        final box = find.widgetWithText(CheckboxListTile, fake.childName(id));
        await app.reveal(box);
        await app.tap(box);
      }
      await app.reveal(app.lookForThese, up: true);
      await app.tap(app.lookForThese);
      expect(find.text(strings.wantedSearchSelectedTitle(2)), findsOneWidget);
      app.expectNoMoreWrites(fake);
      await app.confirm(strings.wantedSearchConfirm(2));
      await app.expectWrite(fake, 'POST command', body: search([2, 3]));
    }

    await app.reveal(app.lookForThese, up: true);
    await app.tap(app.lookForThese);
    await app.waitFor(find.textContaining(strings.wantedItemsOn(6, musicName)));
    await app.waitFor(find.textContaining(strings.wantedItemsOn(6, booksName)));
    app.expectNoMoreWrites(music);
    app.expectNoMoreWrites(books);
    await app.confirm(strings.wantedSearchConfirm(12));
    for (final (fake, command) in [
      (music, 'AlbumSearch'),
      (books, 'BookSearch'),
    ]) {
      await app.expectWrite(
        fake,
        'POST command',
        body: {
          'name': command,
          '${fake.child}Ids': [2, 3, 4, 5, 6, 7],
        },
      );
    }

    await app.openCountedTab(strings.wantedTabCutoff);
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

Finder within(Finder outer, Finder what) =>
    find.descendant(of: outer, matching: what);

void expectAsked(FakeServer server, List<String> paths) =>
    expect(server.requests.map((request) => request.path), containsAll(paths));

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

Object? qualityOf(Map<String, Object?>? body, int index) =>
    switch ((body!['files']! as List<Object?>)[index]) {
      {'quality': {'quality': {'id': final Object id}}} => id,
      _ => null,
    };

final _seen = Expando<int>();

extension on AppHarness {
  Finder libraryTile(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byWidgetPredicate(
      (widget) => widget is LibraryGridTile || widget is LibraryListTile,
    ),
  );

  Future<void> albumsAsRows() async {
    final toggle = find.byKey(const ValueKey('albums-layout-toggle'));
    await waitFor(toggle);
    await reveal(toggle);
    await tap(toggle);
  }

  bool switchValue(Finder finder) =>
      tester.widget<SwitchListTile>(finder).value;

  Future<void> choose(String label, String item) async {
    await tap(
      find.descendant(
        of: find.widgetWithText(InputDecorator, label),
        matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
      ),
    );
    await tap(find.text(item).last);
  }

  Future<void> openAdd(String title) async {
    await tap(find.text(title));
    await tap(button(strings.addItem));
    await waitFor(find.text(strings.addSheetTitle(title)));
    await waitFor(find.widgetWithText(SwitchListTile, strings.addSearchNow));
  }

  Future<void> sendAdd(String service) =>
      tap(button(strings.addToService(service)));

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

  void expectNoMoreWrites(FakeCollection fake) => expect(
    fake.writes.skip(_seen[fake] ?? 0).map((write) => write.line),
    isEmpty,
  );
}
