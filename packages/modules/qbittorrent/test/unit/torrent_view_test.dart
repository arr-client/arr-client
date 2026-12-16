import 'package:flutter_test/flutter_test.dart';
import 'package:qbittorrent/src/models/torrent.dart';
import 'package:qbittorrent/src/models/torrent_view.dart';

Torrent _t(
  String name, {
  String state = 'downloading',
  int? eta,
  num ratio = 0,
  int seeds = 0,
}) => Torrent.empty(name.padRight(40, '0')).apply({
  'name': name,
  'state': state,
  'eta': eta ?? 8640000,
  'ratio': ratio,
  'num_seeds': seeds,
});

List<String> _names(
  List<Torrent> torrents,
  TorrentSort sort, {
  TorrentGroup? group,
}) => [
  for (final torrent in arrangeTorrents(
    torrents,
    view: TorrentView(sort: sort, group: group),
    name: '',
  ))
    torrent.name,
];

void main() {
  group('time left', () {
    test('puts the soonest first and no estimate last', () {
      final list = [
        _t('none'),
        _t('long', eta: 5000),
        _t('soon', eta: 10),
        _t('zero', eta: 0),
      ];

      expect(_names(list, TorrentSort.timeLeft), [
        'zero',
        'soon',
        'long',
        'none',
      ]);
    });

    test('breaks equal estimates and missing estimates by name', () {
      final list = [_t('b', eta: 60), _t('d'), _t('a', eta: 60), _t('c')];

      expect(_names(list, TorrentSort.timeLeft), ['a', 'b', 'c', 'd']);
    });

    test('treats the infinite estimate of qBittorrent as none', () {
      final list = [_t('inf', eta: 8640000), _t('some', eta: 8639999)];

      expect(_names(list, TorrentSort.timeLeft), ['some', 'inf']);
    });
  });

  group('time left of a finished torrent', () {
    test('is no estimate, so it sorts after a downloading torrent', () {
      final finished = Torrent.empty('f'.padRight(40, '0')).apply({
        'name': 'finished',
        'state': 'stalledUP',
        'progress': 1,
        'eta': 300,
      });
      final list = [finished, _t('downloading', eta: 9000)];

      expect(finished.timeLeft, isNull);
      expect(_names(list, TorrentSort.timeLeft), ['downloading', 'finished']);
    });
  });

  group('ratio', () {
    test('puts the highest first and an unknown ratio last', () {
      final list = [
        _t('unknown', ratio: -1),
        _t('low', ratio: 0.5),
        _t('zero'),
        _t('high', ratio: 3.25),
      ];

      expect(_names(list, TorrentSort.ratio), [
        'high',
        'low',
        'zero',
        'unknown',
      ]);
    });

    test('breaks equal ratios by name and keeps unknown ones together', () {
      final list = [
        _t('d', ratio: -1),
        _t('b', ratio: 1),
        _t('c', ratio: -1),
        _t('a', ratio: 1),
      ];

      expect(_names(list, TorrentSort.ratio), ['a', 'b', 'c', 'd']);
    });
  });

  group('seeds', () {
    test('puts the most first and breaks ties by name', () {
      final list = [
        _t('b', seeds: 4),
        _t('none'),
        _t('a', seeds: 4),
        _t('many', seeds: 90),
      ];

      expect(_names(list, TorrentSort.seeds), ['many', 'a', 'b', 'none']);
    });
  });

  group('seeding filter', () {
    final list = [
      _t('down'),
      _t('up', state: 'uploading'),
      _t('forced', state: 'forcedUP'),
      _t('idle', state: 'stalledUP'),
      _t('queued', state: 'queuedUP'),
      _t('checking', state: 'checkingUP'),
      _t('paused', state: 'pausedUP'),
      _t('stopped', state: 'stoppedUP'),
      _t('stalled', state: 'stalledDL'),
      _t('forceddown', state: 'forcedDL'),
      _t('error', state: 'error'),
    ];

    test('keeps what qBittorrent calls uploading and nothing else', () {
      expect(_names(list, TorrentSort.name, group: TorrentGroup.seeding), [
        'checking',
        'forced',
        'idle',
        'queued',
        'up',
      ]);
    });

    test('does not change the Completed group', () {
      expect(_names(list, TorrentSort.name, group: TorrentGroup.completed), [
        'forced',
        'idle',
        'paused',
        'queued',
        'stopped',
        'up',
      ]);
    });

    test('is not a state of a torrent', () {
      expect(_t('up', state: 'uploading').group, TorrentGroup.completed);
      expect(_t('up', state: 'uploading').seeding, isTrue);
      expect(_t('down').seeding, isFalse);
    });
  });
}
