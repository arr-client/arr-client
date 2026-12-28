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

const films = 'Reels';
const shows = 'Box sets';
const client = 'qBittorrent';

const twoReads = Duration(seconds: 10);

final shared = lookupUiLocalizations(const Locale('en'));

const anchorHash = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const packHash = 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';
const lonelyHash = 'CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC';

String from(String percent) => strings.clientProgressFrom(client, percent);

void main() {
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
      strings.queueGlanceReadyIn('10 min'),
    ]);
    await app.waitFor(within(row(1), app.barAt(0.5)));
    expect(within(row(1), find.textContaining(client)), findsNothing);

    await expectRow(row(2), ['Brisk.Usenet']);
    expect(within(row(2), find.textContaining('SABnzbd')), findsNothing);
    final unavailable = find.text(strings.clientProgressUnavailable(client));
    expect(unavailable, findsNothing);

    await app.tap(find.text('Brisk.Usenet'));
    await app.waitFor(find.text(strings.queueService));
    await app.waitFor(find.textContaining('SABnzbd'));
    expect(find.textContaining('$client:'), findsNothing);
    await app.back();

    await app.tap(find.text('Anchor.Active'));
    await app.waitFor(find.text(strings.queueService));
    for (final fact in [
      '${from('37%')} · ${strings.clientStateDownloading}',
      '${shared.speedPerSecond(shared.sizeMebibytes('2.0'))} · '
          '${strings.queueTimeLeft(shared.durationMinutes(12))}',
    ]) {
      await app.waitFor(find.textContaining(fact));
    }
    expect(find.text(strings.clientProgressWholeDownload), findsNothing);

    torrent
      ..['progress'] = 0.61
      ..['state'] = 'pausedDL'
      ..['dlspeed'] = 0;
    await app.waitFor(
      find.textContaining('${from('61%')} · ${strings.clientStatePaused}'),
    );
    expect(
      find.textContaining(shared.speedPerSecond(shared.sizeMebibytes('2.0'))),
      findsNothing,
      reason: 'the speed of a paused torrent',
    );
    await app.back();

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
    await expectRow(row(1), ['Anchor.Active']);

    await app.tap(find.text('Anchor.Active'));
    await app.waitFor(find.text(strings.queueService));
    await app.waitFor(
      find.textContaining('${from('80%')} · ${strings.clientStateDownloading}'),
    );
    torrent['progress'] = 0.9;
    await app.waitFor(find.textContaining(from('90%')));
    await app.back();

    await app.goTo(strings.navLibrary);
    await app.openTab(strings.tabMovies);
    await app.tap(app.libraryItem('Amber Anchor'));
    await app.waitFor(find.text(strings.downloadSlotTitle));
    await app.reveal(find.text(strings.downloadSlotTitle));
    await app.waitFor(find.textContaining(from('90%')));
    torrent['progress'] = 0.95;
    await app.waitFor(find.textContaining(from('95%')));
    expect(find.textContaining('$client:'), findsOneWidget);
    expect(unavailable, findsNothing);

    expect(qbServer.writes, isEmpty);
    expect(qbServer.paths, {'/api/v2/app/version', '/api/v2/sync/maindata'});
    expect(radarr.changes, isEmpty);
  });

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
      await app.reveal(row(id));
      expect(within(row(id), find.textContaining(client)), findsNothing);
      expect(within(row(id), whole), findsNothing);
      await app.tap(row(id));
      await app.waitFor(find.text(strings.queueService));
      await app.waitFor(
        find.textContaining('${from('40%')} · ${strings.clientStateStalled}'),
      );
      await app.waitFor(whole);
      await app.back();
    }
    await app.reveal(row(4));
    await app.tap(row(4));
    await app.waitFor(find.text(strings.queueService));
    await app.waitFor(find.textContaining(from('70%')));
    expect(whole, findsNothing);
    await app.back();

    await app.goTo(strings.navLibrary);
    await app.openTab(strings.tabSeries);
    await app.tap(app.libraryItem('Harbor Lights'));
    await app.waitFor(find.text(strings.downloadSlotTitle));
    await app.reveal(find.text(strings.downloadSlotTitle));
    await app.waitFor(find.textContaining(from('40%')));
    expect(find.textContaining(from('40%')), findsOneWidget);
    expect(whole, findsOneWidget);
    expect(find.text(strings.downloadSlotEntries(3)), findsOneWidget);

    expect(qbServer.writes, isEmpty);
    expect(sonarr.changes, isEmpty);
  });

  appTest('keeps the queue working with the server figures and says that live '
      'progress is unavailable when the client cannot be read', (app) async {
    final radarr = FakeActivity.movies(apiKey: key)
      ..download(1, 'Anchor.Active', more: {'downloadId': anchorHash});
    final qb = FakeQbittorrent(apiKey: clientKey)
      ..torrent(anchorHash.toLowerCase(), progress: 0.37);
    var failing = true;
    final reads = <DateTime>[];
    final qbServer = await app.serve((request) {
      if (request.path == '/api/v2/sync/maindata') {
        reads.add(DateTime.now());
        if (failing) return const Reply(503);
      }
      return qb.call(request);
    });
    final reels = await app.link(radarr, films, await app.serve(radarr.call));
    await app.connect('qbittorrent', client, qbServer, apiKey: clientKey);
    await qbServer.close();

    final row = find.byKey(ValueKey(reels.entry(1)));
    await app.goTo(strings.navActivity);
    await app.waitFor(find.text(strings.clientProgressUnavailable(client)));
    await app.waitFor(within(row, app.barAt(0.5)));
    expect(within(row, find.textContaining('$client:')), findsNothing);

    await app.tap(find.text('Anchor.Active'));
    await app.waitFor(find.text(strings.queueService));
    await app.waitFor(find.text(strings.clientProgressUnavailable(client)));
    await app.waitFor(find.textContaining('50%'));
    await app.back();

    await qbServer.reopen();
    await app.waitUntil(
      () => reads.isNotEmpty,
      reason: 'a read of the torrents that fails',
      timeout: const Duration(seconds: 45),
    );
    await app.waitFor(find.text(strings.clientProgressUnavailable(client)));
    final last = reads.last;
    failing = false;
    await app.tap(app.button(shared.retry));
    await app.waitUntilGone(
      find.text(strings.clientProgressUnavailable(client)),
    );
    await app.tap(find.text('Anchor.Active'));
    await app.waitFor(find.text(strings.queueService));
    await app.waitFor(find.textContaining(from('37%')));
    await app.back();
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

typedef _Linked = ({String id, FakeServer server});

extension on _Linked {
  ({String instanceId, int id}) entry(int id) => (instanceId: this.id, id: id);
}

extension on AppHarness {
  Future<_Linked> link(
    FakeActivity fake,
    String name,
    FakeServer server,
  ) async => (
    id: await connect(fake.type, name, server, apiKey: fake.apiKey),
    server: server,
  );

  Finder libraryItem(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byWidgetPredicate(
      (widget) => widget is LibraryGridTile || widget is LibraryListTile,
    ),
  );

  Future<void> idle(Duration time) async {
    final end = DateTime.now().add(time);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}
