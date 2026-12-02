/// User story 7, "See how far a download has really got" (spec.md), in the
/// running app on a device, against a Radarr, a Sonarr and a qBittorrent that
/// the test runs on the device itself.
///
/// The qBittorrent takes an API key, so that the app has no reason to send it
/// anything but reads: every test ends by checking that it received no other
/// request (FR-031). The services are saved without going through their forms,
/// which `connect_test.dart` covers.
library;

import 'package:arr_client/features/library/library_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'support/fake_activity.dart';
import 'support/fake_qbittorrent.dart';
import 'support/fake_server.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';
const clientKey = 'zq-client-key-0123';

/// The names the services are saved under, which no tab or button has.
const films = 'Reels';
const shows = 'Box sets';
const client = 'qBittorrent';

/// A pause longer than two of the reads.
const twoReads = Duration(seconds: 10);

final shared = lookupUiLocalizations(const Locale('en'));

/// As a Servarr writes the hash of a download, and qBittorrent does not.
const anchorHash = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const packHash = 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';
const lonelyHash = 'CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC';

/// What the app says of a torrent that is [percent] done.
String from(String percent) => strings.clientProgressFrom(client, percent);

void main() {
  // Scenarios 1, 3 and 5.
  appTest('shows the client figures beside those of the server, only for what '
      'it has, keeps them current while shown and reads nothing else', (
    app,
  ) async {
    final radarr = FakeActivity.movies(apiKey: key)
      ..download(1, 'Anchor.Active', more: {'downloadId': anchorHash})
      ..download(
        2,
        'Brisk.Usenet',
        more: {
          'downloadId': 'SABnzbd_nzo_zq1',
          'downloadClient': 'SABnzbd',
          'protocol': 'usenet',
        },
      );
    final qb = FakeQbittorrent(apiKey: clientKey);
    // The client's figure is another than the server's 50%, and its hash is
    // written in lower case.
    final torrent = qb.torrent(anchorHash.toLowerCase(), progress: 0.37);
    final qbServer = await app.serve(qb.call);
    final reels = await app.link(radarr, films, await app.serve(radarr.call));
    await app.connect('qbittorrent', client, qbServer, apiKey: clientKey);

    Finder row(int id) => find.byKey(ValueKey(reels.entry(id)));
    Future<void> expectRow(Finder row, List<String> facts) async {
      for (final fact in facts) {
        await app.waitFor(within(row, find.textContaining(fact)));
      }
    }

    await app.goTo(strings.navActivity);
    await expectRow(row(1), [
      'Anchor.Active',
      // The server's own figure stays.
      '50%',
      '${from('37%')} · ${strings.clientStateDownloading}',
      '${shared.speedPerSecond(shared.sizeMebibytes('2.0'))} · '
          '${strings.queueTimeLeft(shared.durationMinutes(12))}',
    ]);
    // One torrent does not stand for several entries.
    expect(
      within(row(1), find.text(strings.clientProgressWholeDownload)),
      findsNothing,
    );

    // A download that no torrent is for has the server's figures alone, and
    // the client being read is not said to be unavailable.
    await expectRow(row(2), ['Brisk.Usenet', '50%', 'SABnzbd']);
    expect(within(row(2), find.textContaining('$client:')), findsNothing);
    final unavailable = find.text(strings.clientProgressUnavailable(client));
    expect(unavailable, findsNothing);

    // Without being asked, while the queue is on screen.
    torrent
      ..['progress'] = 0.61
      ..['state'] = 'pausedDL'
      ..['dlspeed'] = 0;
    await expectRow(row(1), ['${from('61%')} · ${strings.clientStatePaused}']);
    expect(
      within(
        row(1),
        find.textContaining(shared.speedPerSecond(shared.sizeMebibytes('2.0'))),
      ),
      findsNothing,
      reason: 'the speed of a paused torrent',
    );

    // Not once another page is shown. One read may still be on its way.
    await app.goTo(strings.navMore);
    await app.idle(const Duration(seconds: 2));
    final before = qbServer.torrentReads;
    await app.idle(twoReads);
    expect(qbServer.torrentReads, before);

    torrent
      ..['progress'] = 0.8
      ..['state'] = 'downloading'
      ..['dlspeed'] = 2097152;
    await app.goTo(strings.navActivity);
    await expectRow(row(1), [
      '${from('80%')} · ${strings.clientStateDownloading}',
    ]);

    // The details of the entry.
    await app.tap(find.text('Anchor.Active'));
    await app.waitFor(find.text(strings.queueService));
    await app.waitFor(
      find.textContaining('${from('80%')} · ${strings.clientStateDownloading}'),
    );
    torrent['progress'] = 0.9;
    await app.waitFor(find.textContaining(from('90%')));
    await app.back();

    // The page of the movie.
    await app.goTo(strings.navLibrary);
    await app.openTab(strings.tabMovies);
    await app.tap(app.libraryItem('Amber Anchor'));
    await app.waitFor(find.text('An overview of Amber Anchor.'));
    await app.reveal(find.text(strings.downloadSlotTitle));
    await app.waitFor(find.textContaining(from('90%')));
    torrent['progress'] = 0.95;
    await app.waitFor(find.textContaining(from('95%')));
    // Only the torrent's own entry has them.
    expect(find.textContaining('$client:'), findsOneWidget);
    expect(unavailable, findsNothing);

    // Scenario 5: nothing was sent to the client but reads of its torrents,
    // and nothing was changed in the services either.
    expect(qbServer.writes, isEmpty);
    expect(qbServer.paths, {'/api/v2/app/version', '/api/v2/torrents/info'});
    expect(radarr.changes, isEmpty);
  });

  // Scenario 2.
  appTest('shows each entry of one torrent the figures of the whole torrent, '
      'and says so', (app) async {
    final sonarr = FakeActivity.series(apiKey: key);
    for (var id = 1; id <= 3; id++) {
      sonarr.download(
        id,
        'Harbor.Lights.S01.Pack',
        more: {'episodeId': id, 'downloadId': packHash},
      );
    }
    sonarr.download(
      4,
      'Harbor.Lights.S01E01.Single',
      more: {'episodeId': 1, 'downloadId': lonelyHash},
    );
    final qb = FakeQbittorrent(apiKey: clientKey)
      ..torrent(packHash.toLowerCase(), progress: 0.4, state: 'stalledDL')
      ..torrent(lonelyHash.toLowerCase(), progress: 0.7);
    final qbServer = await app.serve(qb.call);
    final boxes = await app.link(sonarr, shows, await app.serve(sonarr.call));
    await app.connect('qbittorrent', client, qbServer, apiKey: clientKey);

    Finder row(int id) => find.byKey(ValueKey(boxes.entry(id)));
    final whole = find.text(strings.clientProgressWholeDownload);

    await app.goTo(strings.navActivity);
    for (var id = 1; id <= 3; id++) {
      await app.waitFor(
        within(
          row(id),
          find.textContaining('${from('40%')} · ${strings.clientStateStalled}'),
        ),
      );
      await app.waitFor(within(row(id), whole));
    }
    await app.waitFor(within(row(4), find.textContaining(from('70%'))));
    expect(within(row(4), whole), findsNothing);

    // The page of the series shows the block once, for its three entries.
    await app.goTo(strings.navLibrary);
    await app.openTab(strings.tabSeries);
    await app.tap(app.libraryItem('Harbor Lights'));
    await app.waitFor(find.text('An overview of Harbor Lights.'));
    await app.reveal(find.text(strings.downloadSlotTitle));
    await app.waitFor(find.textContaining(from('40%')));
    expect(find.textContaining(from('40%')), findsOneWidget);
    expect(whole, findsOneWidget);
    expect(find.text(strings.downloadSlotEntries(3)), findsOneWidget);

    expect(qbServer.writes, isEmpty);
    expect(sonarr.changes, isEmpty);
  });

  // Scenario 4.
  appTest('keeps the queue working with the server figures and says that live '
      'progress is unavailable when the client cannot be read', (app) async {
    final radarr = FakeActivity.movies(apiKey: key)
      ..download(1, 'Anchor.Active', more: {'downloadId': anchorHash});
    final qb = FakeQbittorrent(apiKey: clientKey)
      ..torrent(anchorHash.toLowerCase(), progress: 0.37);
    // Once it is back it still fails to answer the torrents, until [failing]
    // is cleared, and when each such read arrived is kept.
    var failing = true;
    final reads = <DateTime>[];
    final qbServer = await app.serve((request) {
      if (request.path == '/api/v2/torrents/info') {
        reads.add(DateTime.now());
        if (failing) return const Reply(503);
      }
      return qb.call(request);
    });
    final reels = await app.link(radarr, films, await app.serve(radarr.call));
    await app.connect('qbittorrent', client, qbServer, apiKey: clientKey);
    // Added, and then gone.
    await qbServer.close();

    final row = find.byKey(ValueKey(reels.entry(1)));
    await app.goTo(strings.navActivity);
    await app.waitFor(find.text(strings.clientProgressUnavailable(client)));
    await app.waitFor(within(row, find.textContaining('50%')));
    expect(within(row, find.textContaining('$client:')), findsNothing);

    // The details of the entry say the same.
    await app.tap(find.text('Anchor.Active'));
    await app.waitFor(find.text(strings.queueService));
    await app.waitFor(find.text(strings.clientProgressUnavailable(client)));
    await app.waitFor(find.textContaining('50%'));
    await app.back();

    // Back, but still failing: the notice stays, and the polling goes on with
    // pauses of 8 s and more after each failure.
    await qbServer.reopen();
    await app.waitUntil(
      () => reads.isNotEmpty,
      reason: 'a read of the torrents that fails',
      timeout: const Duration(seconds: 45),
    );
    await app.waitFor(find.text(strings.clientProgressUnavailable(client)));
    // The client answers now. The next poll is 16 s after the last read, so
    // a read before that is the user's.
    final last = reads.last;
    failing = false;
    await app.tap(app.button(shared.retry));
    await app.waitFor(within(row, find.textContaining(from('37%'))));
    await app.waitUntilGone(
      find.text(strings.clientProgressUnavailable(client)),
    );
    final answered = reads.firstWhere((time) => time.isAfter(last));
    expect(
      answered.difference(last),
      lessThan(const Duration(seconds: 15)),
      reason: 'the read that recovered was not one of the polling',
    );

    expect(qbServer.writes, isEmpty);
    expect(radarr.changes, isEmpty);
  });
}

Finder within(Finder outer, Finder what) =>
    find.descendant(of: outer, matching: what);

/// A service that was saved, and the server that is it.
typedef _Linked = ({String id, FakeServer server});

extension on _Linked {
  /// The key of its queue entry [id].
  ({String instanceId, int id}) entry(int id) => (instanceId: this.id, id: id);
}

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
}
