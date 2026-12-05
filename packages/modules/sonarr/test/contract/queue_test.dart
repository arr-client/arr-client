import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _unmatched = 371094;
const _packFirst = 1759242772;
const _packSecond = 97818252;
const _upgrade = 368489279;
const _stalled = 1681750526;
const _delayed = 968557673;
const _completed = 1570342524;

Future<Map<int, QueueItem>> _queue(Harness harness) async => {
  for (final item in await ok(harness.queue.queue(withEpisodes: true)))
    item.id: item,
};

Future<QueueItem> _entryWith(Map<String, Object?> changes) async {
  final harness = Harness();
  byId(harness.server.queue, _completed).addAll(changes);
  return (await _queue(harness))[_completed]!;
}

void main() {
  test('the whole queue, unmatched downloads included', () async {
    final queue = await _queue(Harness());

    expect(
      queue.keys,
      unorderedEquals([
        _unmatched,
        _packFirst,
        _packSecond,
        _upgrade,
        _stalled,
        _delayed,
        _completed,
      ]),
    );
  });

  test('an entry names its episode and series', () async {
    final entry = (await _queue(Harness()))[_stalled]!;

    expect(entry.itemRef, episodeRef(16));
    expect(entry.parent, seriesRef(1));
  });

  group('the numbering of the episode', () {
    test('is asked for with the episode and series, once', () async {
      final harness = Harness();

      await ok(harness.queue.queue(withEpisodes: true));

      final asked = harness.server.requests.where(
        (r) => r.path == 'api/v3/queue',
      );
      expect(asked, hasLength(1));
      expect(asked.single.query['includeEpisode'], ['true']);
      expect(asked.single.query['includeSeries'], ['true']);
    });

    test('is not asked for unless wanted, as by a background check', () async {
      final harness = Harness();

      final items = await ok(harness.queue.queue());

      final asked = harness.server.requests.where(
        (r) => r.path == 'api/v3/queue',
      );
      expect(asked.single.query.containsKey('includeEpisode'), isFalse);
      expect(asked.single.query.containsKey('includeSeries'), isFalse);
      expect(items.map((item) => item.episode), everyElement(isNull));
    });

    test('is not asked for by what only needs the ids of the queue', () async {
      final harness = Harness();

      await ok(harness.library.children(seriesRef(1)));

      final asked = harness.server.requests.where(
        (r) => r.path == 'api/v3/queue',
      );
      expect(asked, hasLength(1));
      expect(asked.single.query.containsKey('includeEpisode'), isFalse);
      expect(asked.single.query.containsKey('includeSeries'), isFalse);
    });

    test('is that of the episode the entry is for', () async {
      final entry = (await _queue(Harness()))[_stalled]!;
      final raw = byId(Harness().server.queue, _stalled);
      final episode = raw['episode']! as Map<String, Object?>;

      expect(entry.episode?.seasonNumber, episode['seasonNumber']);
      expect(entry.episode?.episodeNumber, episode['episodeNumber']);
      expect(entry.episode?.seriesType, SeriesType.standard);
    });

    test('of an anime has its absolute number', () async {
      final harness = Harness();
      final raw = byId(harness.server.queue, _stalled);
      (raw['episode']! as Map<String, Object?>)['absoluteEpisodeNumber'] = 105;
      raw['series'] = {
        ...raw['series']! as Map<String, Object?>,
        'seriesType': 'anime',
      };

      final entry = (await _queue(harness))[_stalled]!;

      expect(entry.episode?.seriesType, SeriesType.anime);
      expect(entry.episode?.absoluteEpisodeNumber, 105);
    });

    test('of a daily series has the day it aired', () async {
      final harness = Harness();
      final raw = byId(harness.server.queue, _stalled);
      (raw['episode']! as Map<String, Object?>)['airDate'] = '2026-12-01';
      raw['series'] = {
        ...raw['series']! as Map<String, Object?>,
        'seriesType': 'daily',
      };

      final entry = (await _queue(harness))[_stalled]!;

      expect(entry.episode?.seriesType, SeriesType.daily);
      expect(entry.episode?.airDay, DateTime.utc(2026, 12, 1));
    });

    test('is none for a download the server cannot match, or one it sends '
        'without the episode', () async {
      final harness = Harness();
      byId(harness.server.queue, _stalled).remove('episode');

      final queue = await _queue(harness);

      expect(queue[_unmatched]!.episode, isNull);
      expect(queue[_stalled]!.episode, isNull);
    });
  });

  test('an unmatched download names neither', () async {
    final entry = (await _queue(Harness()))[_unmatched]!;

    expect(entry.itemRef, isNull);
    expect(entry.parent, isNull);
  });

  test('a release of two episodes is two entries of one download', () async {
    final queue = await _queue(Harness());

    expect(queue[_packFirst]!.itemRef, episodeRef(18));
    expect(queue[_packSecond]!.itemRef, episodeRef(19));
    expect(queue[_packFirst]!.downloadId, queue[_packSecond]!.downloadId);
  });

  test('maps the fields of an entry', () async {
    final harness = Harness();
    final raw = byId(harness.server.queue, _upgrade);

    final entry = (await _queue(harness))[_upgrade]!;

    expect(entry.title, raw['title']);
    expect(entry.downloadId, raw['downloadId']);
    expect(entry.downloadClient, raw['downloadClient']);
    expect(entry.protocol, DownloadProtocol.torrent);
    expect(entry.quality?.id, 3);
    expect(entry.quality?.name, 'WEBDL-1080p');
    expect(entry.sizeLeft, 1468006400);
    expect(entry.progress, 0);
    expect(entry.eta, isNull);
    expect(entry.status, QueueStatus.warning);
    expect(entry.trackedState, TrackedState.downloading);
    expect(entry.messages, contains(raw['errorMessage']));
    expect(entry.needsManualImport, isFalse);
  });

  test('a completed download waiting for a manual import', () async {
    final harness = Harness();
    final raw = byId(harness.server.queue, _completed);
    final reason = (raw['statusMessages']! as List).single as Map;

    final entry = (await _queue(harness))[_completed]!;

    expect(entry.status, QueueStatus.completed);
    expect(entry.trackedState, TrackedState.importPending);
    expect(entry.severity, QueueSeverity.warning);
    expect(
      entry.messages,
      anyElement(contains((reason['messages'] as List).single)),
    );
    expect(entry.progress, 1);
    expect(entry.sizeLeft, 0);
    expect(entry.needsManualImport, isTrue);
  });

  test('a delayed release has no download yet', () async {
    final entry = (await _queue(Harness()))[_delayed]!;

    expect(entry.status, QueueStatus.delayed);
    expect(entry.trackedState, TrackedState.unknown);
    expect(entry.downloadId, isNull);
    expect(entry.downloadClient, isNull);
    expect(entry.eta?.inSeconds, 12 * 60 + 8);
  });

  test('time left of more than a day', () async {
    final entry = await _entryWith({'timeleft': '1.02:03:04'});

    expect(
      entry.eta,
      const Duration(days: 1, hours: 2, minutes: 3, seconds: 4),
    );
  });

  test('progress is the share downloaded', () async {
    expect((await _entryWith({'size': 1000, 'sizeleft': 250})).progress, 0.75);
    expect((await _entryWith({'size': 0, 'sizeleft': 0})).progress, 0);
  });

  for (final (name, status) in [
    ('queued', QueueStatus.queued),
    ('paused', QueueStatus.paused),
    ('downloading', QueueStatus.downloading),
    ('delay', QueueStatus.delayed),
    ('completed', QueueStatus.completed),
    ('warning', QueueStatus.warning),
    ('failed', QueueStatus.failed),
    ('downloadClientUnavailable', QueueStatus.downloadClientUnavailable),
    ('fallback', QueueStatus.fallback),
    ('unknown', QueueStatus.unknown),
    ('somethingNew', QueueStatus.unknown),
  ]) {
    test('status $name', () async {
      expect((await _entryWith({'status': name})).status, status);
    });
  }

  for (final (name, state) in [
    ('downloading', TrackedState.downloading),
    ('importPending', TrackedState.importPending),
    ('importBlocked', TrackedState.importBlocked),
    ('importing', TrackedState.importing),
    ('imported', TrackedState.imported),
    ('failedPending', TrackedState.failedPending),
    ('failed', TrackedState.failed),
    ('ignored', TrackedState.ignored),
    ('somethingNew', TrackedState.unknown),
  ]) {
    test('tracked state $name', () async {
      final entry = await _entryWith({'trackedDownloadState': name});

      expect(entry.trackedState, state);
    });
  }

  for (final (name, severity) in [
    ('ok', QueueSeverity.ok),
    ('warning', QueueSeverity.warning),
    ('error', QueueSeverity.error),
    ('somethingNew', QueueSeverity.unknown),
  ]) {
    test('tracked status $name', () async {
      final entry = await _entryWith({'trackedDownloadStatus': name});

      expect(entry.severity, severity);
    });
  }

  test('a blocked import needs a manual one', () async {
    final entry = await _entryWith({'trackedDownloadState': 'importBlocked'});

    expect(entry.needsManualImport, isTrue);
  });

  for (final (name, protocol) in [
    ('usenet', DownloadProtocol.usenet),
    ('somethingNew', DownloadProtocol.unknown),
  ]) {
    test('protocol $name', () async {
      expect((await _entryWith({'protocol': name})).protocol, protocol);
    });
  }

  group('the columns of Sonarr\'s queue', () {
    test('Sonarr offers the controls of the queue', () {
      expect(Harness().queue, isA<QueueControls>());
    });

    test('are sorted and filtered here, not by the server', () async {
      final harness = Harness();

      await ok(harness.queue.queue(withEpisodes: true));

      final asked = harness.server.requests.singleWhere(
        (r) => r.path == 'api/v3/queue',
      );
      for (final name in [
        'sortKey',
        'sortDirection',
        'protocol',
        'status',
        'quality',
        'languages',
        'seriesIds',
      ]) {
        expect(asked.query.containsKey(name), isFalse, reason: name);
      }
    });

    test('are read from the entry, with its series', () async {
      final harness = Harness();
      final raw = byId(harness.server.queue, _completed);

      final entry = (await _queue(harness))[_completed]!;
      final details = entry.details!;

      expect(details.indexer, raw['indexer']);
      expect(details.added, DateTime.utc(2026, 11, 26, 12, 52, 20));
      expect(
        details.estimatedCompletion,
        DateTime.utc(2026, 11, 26, 12, 53, 13),
      );
      expect(details.languages, ['English']);
      expect(details.customFormatScore, 0);
      expect(details.outputPath, raw['outputPath']);
      expect(
        details.seriesTitle,
        (raw['series']! as Map<String, Object?>)['title'],
      );
      expect(entry.size, 146333);
    });

    test('of a download the server cannot match are mostly empty', () async {
      final entry = (await _queue(Harness()))[_unmatched]!;

      expect(entry.details?.seriesTitle, isNull);
      expect(entry.details?.indexer, isNull);
      expect(entry.details?.added, isNull);
      expect(entry.details?.languages, isEmpty);
      expect(entry.details?.outputPath, isNull);
      expect(entry.size, 104857600);
    });

    test(
      'are read without the series when the series is not asked for',
      () async {
        final entry = (await ok(Harness().queue.queue()))
            .singleWhere((item) => item.id == _stalled);

        expect(entry.details?.seriesTitle, isNull);
        expect(entry.details?.indexer, isNotNull);
      },
    );

    test('a custom format score and a language the server names', () async {
      final harness = Harness();
      byId(harness.server.queue, _completed)
        ..['customFormatScore'] = -50
        ..['languages'] = [
          {'id': 2, 'name': 'French'},
          {'id': 1, 'name': 'English'},
        ];

      final entry = (await _queue(harness))[_completed]!;

      expect(entry.details?.customFormatScore, -50);
      expect(entry.details?.languages, ['French', 'English']);
    });

    test('a date the server writes badly is none', () async {
      final entry = await _entryWith({'added': 'yesterday'});

      expect(entry.details?.added, isNull);
    });

    test('sort, filter and the alerts act on what the server sent', () async {
      final queue = (await _queue(Harness())).values.toList();

      final byProgress = const QueueView(sort: QueueSort.progress)
          .apply(queue, (item) => item);
      expect(byProgress.first.progress, 1);
      expect(byProgress.last.progress, 0);

      final usenet = const QueueView(
        filter: QueueFilter(protocols: {DownloadProtocol.usenet}),
      ).apply(queue, (item) => item);
      expect(usenet, isEmpty);

      final pending = const QueueView(
        filter: QueueFilter(statuses: {QueueStatusFilter.importPending}),
      ).apply(queue, (item) => item);
      expect(pending.map((item) => item.id), [_completed]);

      final matched = const QueueView(
        filter: QueueFilter(includeUnknownSeries: false),
      ).apply(queue, (item) => item);
      expect(matched.map((item) => item.id), isNot(contains(_unmatched)));
      expect(matched, hasLength(queue.length - 1));

      expect(QueueChoices.of(queue).languages, ['English']);
      expect(QueueAlerts.of(queue).count, 1);
    });
  });

  test('an empty queue', () async {
    final harness = Harness();
    harness.server.queue.clear();

    expect(await ok(harness.queue.queue()), isEmpty);
  });

  test('a rejected key is a failure', () async {
    final harness = Harness();
    harness.server.always = FakeSonarr.body('', status: 401);

    expect(await failureOf(harness.queue.queue()), isA<AuthFailed>());
  });
}
