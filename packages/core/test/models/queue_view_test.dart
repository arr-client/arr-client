import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

ItemRef _series(int id) =>
    ItemRef(instanceId: 'shows', kind: MediaKind.series, remoteId: id);

QueueItem _entry(
  int id, {
  String title = 'Release',
  QueueStatus status = QueueStatus.downloading,
  TrackedState tracked = TrackedState.downloading,
  QueueSeverity severity = QueueSeverity.ok,
  double progress = 0.5,
  int size = 100,
  Duration? eta,
  DownloadProtocol protocol = DownloadProtocol.torrent,
  String? quality,
  int? series,
  QueueDetails? details,
  List<String> messages = const [],
}) => QueueItem(
  id: id,
  title: title,
  status: status,
  trackedState: tracked,
  severity: severity,
  messages: messages,
  progress: progress,
  sizeLeft: 0,
  size: size,
  eta: eta,
  protocol: protocol,
  quality: quality == null ? null : Quality(id: 1, name: quality),
  parent: series == null ? null : _series(series),
  details: details,
);

List<int> _ids(QueueView view, List<QueueItem> items) => [
  for (final item in view.apply(items, (item) => item)) item.id,
];

void main() {
  group('the warning rule', () {
    test(
      'filter and alerts count the entries QueueEffect says need attention',
      () {
        final items = [
          _entry(1, severity: QueueSeverity.warning),
          _entry(2, severity: QueueSeverity.error),
          _entry(3, status: QueueStatus.warning),
          _entry(
            4,
            tracked: TrackedState.importPending,
            severity: QueueSeverity.warning,
          ),
          _entry(
            5,
            tracked: TrackedState.importBlocked,
            severity: QueueSeverity.error,
          ),
          _entry(6, tracked: TrackedState.failed),
          _entry(7, tracked: TrackedState.importPending),
          _entry(8, status: QueueStatus.warning, messages: ['Stalled']),
        ];

        final shown = _ids(
          QueueView(filter: QueueFilter(statuses: {QueueStatusFilter.warning})),
          items,
        );

        expect(shown, [4, 5, 6, 8]);
        expect(
          QueueAlerts.of(items),
          const QueueAlerts(warnings: 2, errors: 2),
        );
        expect(QueueAlerts.of(items).count, shown.length);
      },
    );
  });

  group('the tile tally', () {
    final items = [
      _entry(1),
      _entry(2),
      _entry(3, status: QueueStatus.paused),
      _entry(4, status: QueueStatus.queued),
      _entry(5, status: QueueStatus.delayed, tracked: TrackedState.downloading),
      _entry(6, tracked: TrackedState.failed),
      _entry(7, status: QueueStatus.failed),
      _entry(8, severity: QueueSeverity.warning, messages: ['Stalled']),
      _entry(9, tracked: TrackedState.importBlocked),
      _entry(10, tracked: TrackedState.importPending),
      _entry(11, tracked: TrackedState.imported),
    ];

    test('splits downloading, waiting and attention without overlap', () {
      final tally = QueueTally.of(items);

      expect(tally.downloading, 2);
      expect(tally.waiting, 4);
      expect(tally.errors, 2);
      expect(tally.warnings, 2);
      expect(tally.attention, 4);
    });

    test('attention is what the alerts and the warning filter count', () {
      final tally = QueueTally.of(items);
      final alerts = QueueAlerts.of(items);
      final filtered = items
          .where(
            (item) =>
                QueueFilter(statuses: {QueueStatusFilter.warning})
                    .matches(item),
          )
          .length;

      expect(tally.errors, alerts.errors);
      expect(tally.warnings, alerts.warnings);
      expect(tally.attention, filtered);
    });

    test('a failed, blocked or stuck entry is never downloading', () {
      for (final item in [
        _entry(1, tracked: TrackedState.failed),
        _entry(2, tracked: TrackedState.failedPending),
        _entry(3, status: QueueStatus.failed),
        _entry(4, tracked: TrackedState.importBlocked),
        _entry(5, status: QueueStatus.warning, messages: ['Stuck']),
        _entry(6, status: QueueStatus.downloadClientUnavailable),
      ]) {
        final tally = QueueTally.of([item]);
        expect(tally.downloading, 0, reason: '${item.id}');
        expect(tally.attention, 1, reason: '${item.id}');
      }
    });

    test('a paused or queued entry is waiting, not downloading', () {
      final tally = QueueTally.of([
        _entry(1, status: QueueStatus.paused),
        _entry(2, status: QueueStatus.queued),
      ]);

      expect(tally.downloading, 0);
      expect(tally.waiting, 2);
    });

    test('entries marked as seen leave the count and are counted apart', () {
      final marks = QueueAlerts.marksOf({'a': items});
      final tally = QueueTally.of(items, instanceId: 'a', seen: marks);

      expect(tally.attention, 0);
      expect(tally.seen, 4);
      expect(tally.downloading, 2);
      expect(QueueTally.of(items, instanceId: 'b', seen: marks).attention, 4);
    });
  });

  group('a filter', () {
    test('with nothing chosen keeps everything', () {
      final items = [_entry(1), _entry(2, series: 1)];

      expect(_ids(const QueueView(), items), [1, 2]);
      expect(const QueueFilter().isEmpty, isTrue);
      expect(const QueueFilter().count, 0);
    });

    test('by status keeps an entry that is any of the statuses chosen', () {
      final items = [
        _entry(1),
        _entry(2, status: QueueStatus.paused),
        _entry(3, status: QueueStatus.queued),
        _entry(
          4,
          status: QueueStatus.completed,
          tracked: TrackedState.importPending,
        ),
        _entry(
          5,
          status: QueueStatus.completed,
          tracked: TrackedState.importBlocked,
          severity: QueueSeverity.warning,
        ),
        _entry(6, status: QueueStatus.failed),
        _entry(7, severity: QueueSeverity.error),
      ];

      List<int> only(Set<QueueStatusFilter> statuses) =>
          _ids(QueueView(filter: QueueFilter(statuses: statuses)), items);

      expect(only({QueueStatusFilter.downloading}), [1, 7]);
      expect(only({QueueStatusFilter.paused}), [2]);
      expect(only({QueueStatusFilter.queued}), [3]);
      expect(only({QueueStatusFilter.importPending}), [4, 5]);
      expect(only({QueueStatusFilter.failed}), [6]);
      expect(only({QueueStatusFilter.warning}), [5, 6]);
      expect(only({QueueStatusFilter.paused, QueueStatusFilter.queued}), [
        2,
        3,
      ]);
    });

    test('by protocol', () {
      final items = [
        _entry(1),
        _entry(2, protocol: DownloadProtocol.usenet),
        _entry(3, protocol: DownloadProtocol.unknown),
      ];

      expect(
        _ids(
          const QueueView(
            filter: QueueFilter(protocols: {DownloadProtocol.usenet}),
          ),
          items,
        ),
        [2],
      );
    });

    test('by quality', () {
      final items = [
        _entry(1, quality: 'WEBDL-1080p'),
        _entry(2, quality: 'HDTV-720p'),
        _entry(3),
      ];

      expect(
        _ids(
          const QueueView(filter: QueueFilter(qualities: {'HDTV-720p'})),
          items,
        ),
        [2],
      );
    });

    test('by language keeps an entry with any of the languages chosen', () {
      final items = [
        _entry(1, details: const QueueDetails(languages: ['English'])),
        _entry(
          2,
          details: const QueueDetails(languages: ['English', 'French']),
        ),
        _entry(3, details: const QueueDetails(languages: ['German'])),
        _entry(4),
      ];

      expect(
        _ids(
          const QueueView(filter: QueueFilter(languages: {'French'})),
          items,
        ),
        [2],
      );
      expect(
        _ids(
          const QueueView(filter: QueueFilter(languages: {'French', 'German'})),
          items,
        ),
        [2, 3],
      );
    });

    test('by series', () {
      final items = [
        _entry(1, series: 1),
        _entry(2, series: 2),
        _entry(3, series: 1),
        _entry(4),
      ];

      expect(
        _ids(QueueView(filter: QueueFilter(series: {_series(1)})), items),
        [1, 3],
      );
    });

    test('can leave out downloads the server cannot match to a series', () {
      final items = [_entry(1, series: 1), _entry(2)];

      expect(
        _ids(
          const QueueView(filter: QueueFilter(includeUnknownSeries: false)),
          items,
        ),
        [1],
      );
      expect(const QueueFilter(includeUnknownSeries: false).count, 1);
    });

    test('applies every choice together and counts the kinds in use', () {
      final items = [
        _entry(1, series: 1, quality: 'HDTV-720p'),
        _entry(2, series: 1, quality: 'WEBDL-1080p'),
        _entry(3, series: 2, quality: 'HDTV-720p'),
        _entry(
          4,
          series: 1,
          quality: 'HDTV-720p',
          protocol: DownloadProtocol.usenet,
        ),
      ];
      final filter = QueueFilter(
        series: {_series(1)},
        qualities: const {'HDTV-720p', 'WEBDL-1080p'},
        protocols: const {DownloadProtocol.torrent},
      );

      expect(_ids(QueueView(filter: filter), items), [1, 2]);
      expect(filter.count, 3);
    });

    test('is equal to another with the same choices', () {
      expect(
        QueueFilter(series: {_series(1)}, qualities: const {'a'}),
        QueueFilter(series: {_series(1)}, qualities: const {'a'}),
      );
      expect(
        QueueFilter(series: {_series(1)}),
        isNot(QueueFilter(series: {_series(2)})),
      );
    });
  });

  group('the order', () {
    final items = [
      _entry(
        1,
        title: 'b',
        progress: 0.2,
        size: 300,
        eta: const Duration(hours: 2),
        details: QueueDetails(
          seriesTitle: 'Zeta',
          added: DateTime.utc(2026, 12, 2),
        ),
      ),
      _entry(
        2,
        title: 'A',
        progress: 0.9,
        size: 100,
        eta: const Duration(minutes: 5),
        details: QueueDetails(
          seriesTitle: 'alpha',
          added: DateTime.utc(2026, 12, 3),
        ),
      ),
      _entry(3, title: 'c', progress: 0.5, size: 200),
    ];

    List<int> sorted(QueueSort sort, {required bool ascending}) =>
        _ids(QueueView(sort: sort, ascending: ascending), items);

    test('by added puts what has no date last either way', () {
      expect(sorted(QueueSort.added, ascending: false), [2, 1, 3]);
      expect(sorted(QueueSort.added, ascending: true), [1, 2, 3]);
    });

    test('by progress', () {
      expect(sorted(QueueSort.progress, ascending: false), [2, 3, 1]);
      expect(sorted(QueueSort.progress, ascending: true), [1, 3, 2]);
    });

    test('by time left puts what has none last either way', () {
      expect(sorted(QueueSort.timeLeft, ascending: true), [2, 1, 3]);
      expect(sorted(QueueSort.timeLeft, ascending: false), [1, 2, 3]);
    });

    test('by title ignores case', () {
      expect(sorted(QueueSort.title, ascending: true), [2, 1, 3]);
      expect(sorted(QueueSort.title, ascending: false), [3, 1, 2]);
    });

    test('by size', () {
      expect(sorted(QueueSort.size, ascending: false), [1, 3, 2]);
      expect(sorted(QueueSort.size, ascending: true), [2, 3, 1]);
    });

    test('by series ignores case and puts what has none last', () {
      expect(sorted(QueueSort.series, ascending: true), [2, 1, 3]);
      expect(sorted(QueueSort.series, ascending: false), [1, 2, 3]);
    });

    test('keeps the order the server gave among equal keys', () {
      final same = [_entry(5), _entry(3), _entry(4)];

      expect(_ids(const QueueView(), same), [5, 3, 4]);
      expect(
        _ids(const QueueView(sort: QueueSort.size, ascending: true), same),
        [5, 3, 4],
      );
    });

    test('is applied to what the filter keeps', () {
      final view = QueueView(
        sort: QueueSort.size,
        ascending: true,
        filter: const QueueFilter(statuses: {QueueStatusFilter.downloading}),
      );

      expect(_ids(view, items), [2, 3, 1]);
    });
  });

  group('the choices', () {
    test('are what the queue holds, sorted, once each', () {
      final choices = QueueChoices.of([
        _entry(
          1,
          series: 2,
          quality: 'b',
          details: const QueueDetails(
            seriesTitle: 'Zeta',
            languages: ['French', 'English'],
          ),
        ),
        _entry(
          2,
          series: 1,
          quality: 'A',
          protocol: DownloadProtocol.usenet,
          details: const QueueDetails(
            seriesTitle: 'Alpha',
            languages: ['English'],
          ),
        ),
        _entry(3, series: 1, quality: 'b', protocol: DownloadProtocol.unknown),
      ]);

      expect(choices.qualities, ['A', 'b']);
      expect(choices.languages, ['English', 'French']);
      expect(choices.protocols, [
        DownloadProtocol.torrent,
        DownloadProtocol.usenet,
      ]);
      expect(choices.series, {_series(2): 'Zeta', _series(1): 'Alpha'});
    });
  });

  group('the alerts', () {
    test('count the warnings and the errors', () {
      final alerts = QueueAlerts.of([
        _entry(1),
        _entry(
          2,
          tracked: TrackedState.importBlocked,
          severity: QueueSeverity.warning,
        ),
        _entry(
          3,
          tracked: TrackedState.importPending,
          severity: QueueSeverity.warning,
        ),
        _entry(4, tracked: TrackedState.failed, severity: QueueSeverity.error),
        _entry(5, severity: QueueSeverity.unknown),
      ]);

      expect(alerts.warnings, 2);
      expect(alerts.errors, 1);
      expect(alerts.count, 3);
    });

    group('marked as seen', () {
      final stuck = _entry(
        2,
        tracked: TrackedState.importBlocked,
        severity: QueueSeverity.warning,
      );
      final failed = _entry(
        4,
        tracked: TrackedState.failed,
        severity: QueueSeverity.error,
      );

      test('leave the count and are counted apart', () {
        final queues = {
          'a': [_entry(1), stuck, failed],
        };

        final alerts = QueueAlerts.ofQueues(
          queues,
          seen: QueueAlerts.marksOf(queues),
        );

        expect(alerts.count, 0);
        expect(alerts.seen, 2);
      });

      test('a new entry is counted', () {
        final before = {
          'a': [stuck],
        };
        final seen = QueueAlerts.marksOf(before);

        final alerts = QueueAlerts.ofQueues({
          'a': [stuck, failed],
        }, seen: seen);

        expect(alerts.errors, 1);
        expect(alerts.warnings, 0);
        expect(alerts.seen, 1);
      });

      test('an entry that changes is counted again', () {
        final seen = QueueAlerts.marksOf({
          'a': [stuck],
        });
        final worse = _entry(
          2,
          tracked: TrackedState.importBlocked,
          severity: QueueSeverity.error,
        );

        final alerts = QueueAlerts.ofQueues({
          'a': [worse],
        }, seen: seen);

        expect(alerts.errors, 1);
        expect(alerts.seen, 0);
      });

      test('are told apart by service', () {
        final seen = QueueAlerts.marksOf({
          'a': [stuck],
        });

        final alerts = QueueAlerts.ofQueues({
          'a': [stuck],
          'b': [stuck],
        }, seen: seen);

        expect(alerts.count, 1);
        expect(alerts.seen, 1);
      });
    });
  });
}
