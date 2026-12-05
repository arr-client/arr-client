import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

ItemRef _series(String instance, int id) =>
    ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id);

BlocklistEntry _entry({ItemRef? ref, DownloadProtocol? protocol}) =>
    BlocklistEntry(
      id: 1,
      sourceTitle: 'Release',
      date: DateTime.utc(2026),
      itemRef: ref,
      protocol: protocol ?? DownloadProtocol.unknown,
    );

void main() {
  group('HistoryFilter', () {
    test('is empty until a kind, series, quality or language is chosen', () {
      const none = HistoryFilter();
      expect(none.isEmpty, isTrue);
      expect(none.sheetCount, 0);
      expect(
        const HistoryFilter(eventType: HistoryEventType.failed).isEmpty,
        isFalse,
      );
      expect(const HistoryFilter(qualities: {1}).isEmpty, isFalse);
      expect(const HistoryFilter(languages: {1}).isEmpty, isFalse);
      expect(HistoryFilter(series: {_series('a', 1)}).isEmpty, isFalse);
    });

    test('counts kinds of filter in the sheet, not the choices', () {
      final filter = HistoryFilter(
        eventType: HistoryEventType.failed,
        series: {_series('a', 1), _series('a', 2)},
        qualities: const {3, 4, 5},
      );
      expect(filter.sheetCount, 2);
      expect(
        const HistoryFilter(eventType: HistoryEventType.failed).sheetCount,
        0,
      );
    });

    test('copies, and clears the kind only when told to', () {
      const filter = HistoryFilter(
        eventType: HistoryEventType.grabbed,
        qualities: {3},
      );
      expect(
        filter.copyWith(languages: {1}).eventType,
        HistoryEventType.grabbed,
      );
      expect(filter.copyWith(clearEventType: true).eventType, isNull);
      expect(filter.copyWith(clearEventType: true).qualities, {3});
      expect(
        filter.copyWith(eventType: HistoryEventType.failed).eventType,
        HistoryEventType.failed,
      );
    });

    test('is equal by value, so a change can be told from none', () {
      expect(
        HistoryFilter(series: {_series('a', 1)}, qualities: const {1, 2}),
        HistoryFilter(series: {_series('a', 1)}, qualities: const {2, 1}),
      );
      expect(
        HistoryFilter(series: {_series('a', 1)}).hashCode,
        HistoryFilter(series: {_series('a', 1)}).hashCode,
      );
      expect(
        const HistoryFilter(qualities: {1}),
        isNot(const HistoryFilter(qualities: {2})),
      );
      expect(
        const HistoryFilter(eventType: HistoryEventType.failed),
        isNot(const HistoryFilter()),
      );
    });

    test('offers the six kinds of Sonarr, and no other', () {
      expect(historyFilterKinds, [
        HistoryEventType.grabbed,
        HistoryEventType.imported,
        HistoryEventType.failed,
        HistoryEventType.deleted,
        HistoryEventType.renamed,
        HistoryEventType.ignored,
      ]);
    });
  });

  group('BlocklistFilter', () {
    test('matches everything when empty', () {
      const filter = BlocklistFilter();
      expect(filter.isEmpty, isTrue);
      expect(filter.matches(_entry()), isTrue);
    });

    test('keeps the chosen series, of the right service', () {
      final filter = BlocklistFilter(series: {_series('a', 1)});
      expect(filter.count, 1);
      expect(filter.matches(_entry(ref: _series('a', 1))), isTrue);
      expect(filter.matches(_entry(ref: _series('a', 2))), isFalse);
      expect(filter.matches(_entry(ref: _series('b', 1))), isFalse);
      expect(filter.matches(_entry()), isFalse);
    });

    test('keeps the chosen protocols', () {
      const filter = BlocklistFilter(protocols: {DownloadProtocol.torrent});
      expect(
        filter.matches(_entry(protocol: DownloadProtocol.torrent)),
        isTrue,
      );
      expect(
        filter.matches(_entry(protocol: DownloadProtocol.usenet)),
        isFalse,
      );
      expect(filter.matches(_entry()), isFalse);
    });

    test('applies every kind together', () {
      final filter = BlocklistFilter(
        series: {_series('a', 1)},
        protocols: const {DownloadProtocol.usenet},
      );
      expect(filter.count, 2);
      expect(
        filter.matches(
          _entry(ref: _series('a', 1), protocol: DownloadProtocol.usenet),
        ),
        isTrue,
      );
      expect(
        filter.matches(
          _entry(ref: _series('a', 1), protocol: DownloadProtocol.torrent),
        ),
        isFalse,
      );
      expect(
        filter.matches(
          _entry(ref: _series('a', 2), protocol: DownloadProtocol.usenet),
        ),
        isFalse,
      );
    });

    test('is equal by value', () {
      expect(
        BlocklistFilter(series: {_series('a', 1)}),
        BlocklistFilter(series: {_series('a', 1)}),
      );
      expect(
        const BlocklistFilter(protocols: {DownloadProtocol.torrent}),
        isNot(const BlocklistFilter()),
      );
    });
  });
}
