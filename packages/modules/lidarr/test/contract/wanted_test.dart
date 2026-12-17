import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

typedef _Read = ServiceResult<ResultPage<LibraryItem>> Function(
  WantedProvider wanted, {
  int page,
});

final _lists = <String, (_Read, String)>{
  'missing': (
    (wanted, {page = 1}) => wanted.missing(page: page),
    'overview_wanted_missing',
  ),
  'cutoff': (
    (wanted, {page = 1}) => wanted.cutoffUnmet(page: page),
    'overview_wanted_cutoff',
  ),
};

void main() {
  for (final MapEntry(key: path, value: (read, fixture)) in _lists.entries) {
    group(path, () {
      test('monitored albums, a page at a time, in the order given', () async {
        final harness = Harness();

        final page = await ok(read(harness.wanted));

        final request = harness.server.requests.singleWhere(
          (request) => request.path == 'api/v1/wanted/$path',
        );
        expect(request.query['page'], ['1']);
        expect(request.query['monitored'], ['true']);
        expect(request.query['includeArtist'], ['true']);
        expect(page.page, 1);
        expect(page.hasMore, isFalse);
        expect(page.items, everyElement(isA<Album>()));
        expect(page.items.map((item) => item.ref), [
          for (final r in pageRecords(fixture)) albumRef(r['id']! as int),
        ]);
      });

      test('names the artist of each album', () async {
        final raw = pageRecords(fixture).first;
        final artist = raw['artist']! as Map<String, Object?>;

        final item = (await ok(read(Harness().wanted))).items.first;

        expect(item.title, raw['title']);
        expect(item.parent, artistRef(raw['artistId']! as int));
        expect(item.parentTitle, artist['artistName']);
      });

      test('caches nothing', () async {
        final harness = Harness();

        await ok(read(harness.wanted));

        expect(await harness.cache.read(MediaKind.album), isNull);
      });
    });
  }

  test('a missing page says how many albums are missing in all', () async {
    final harness = Harness();

    final page = await ok(harness.wanted.missing());

    final request = harness.server.requests.singleWhere(
      (request) => request.path == 'api/v1/wanted/missing',
    );
    expect(request.query['pageSize'], ['50']);
    expect(page.total, pageRecords('overview_wanted_missing').length);
    expect(page.items.length, lessThanOrEqualTo(page.total!));
  });

  test('the states of missing and cutoff albums', () async {
    final harness = Harness()..server.queue.clear();

    final missing = (await ok(harness.wanted.missing())).items;
    final cutoff = (await ok(harness.wanted.cutoffUnmet())).items;

    expect(
      {for (final item in missing) item.ref.remoteId: item.state},
      {3: ItemState.missing, 1: ItemState.partial},
    );
    expect(
      {for (final item in cutoff) item.ref.remoteId: item.state},
      {2: ItemState.downloaded, 1: ItemState.partial},
    );
  });

  test('a queued album shows as downloading, or needs attention', () async {
    final stuck = (await ok(Harness().wanted.missing())).items;
    final harness = Harness();
    harness.server.queue.forEach(makeHealthy);
    final moving = (await ok(harness.wanted.missing())).items;

    expect(
      stuck.map((item) => item.state),
      everyElement(ItemState.needsAttention),
    );
    expect(
      moving.map((item) => item.state),
      everyElement(ItemState.downloading),
    );
  });

  test('fails when the queue cannot be read', () async {
    final harness = Harness();
    harness.server.overrides['queue'] = FakeLidarr.body('', status: 500);

    expect(await failureOf(harness.wanted.missing()), isA<ServerError>());
  });
}
