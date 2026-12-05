import 'package:flutter/foundation.dart';

import 'blocklist_entry.dart';
import 'download_protocol.dart';
import 'history_event_type.dart';
import 'item_ref.dart';

const historyFilterKinds = [
  HistoryEventType.grabbed,
  HistoryEventType.imported,
  HistoryEventType.failed,
  HistoryEventType.deleted,
  HistoryEventType.renamed,
  HistoryEventType.ignored,
];

final class HistoryFilter {
  const HistoryFilter({
    this.eventType,
    this.series = const {},
    this.qualities = const {},
    this.languages = const {},
  });

  final HistoryEventType? eventType;

  final Set<ItemRef> series;

  final Set<int> qualities;

  final Set<int> languages;

  int get sheetCount => [
    series.isNotEmpty,
    qualities.isNotEmpty,
    languages.isNotEmpty,
  ].where((on) => on).length;

  bool get isEmpty => eventType == null && sheetCount == 0;

  HistoryFilter copyWith({
    HistoryEventType? eventType,
    bool clearEventType = false,
    Set<ItemRef>? series,
    Set<int>? qualities,
    Set<int>? languages,
  }) => HistoryFilter(
    eventType: clearEventType ? null : eventType ?? this.eventType,
    series: series ?? this.series,
    qualities: qualities ?? this.qualities,
    languages: languages ?? this.languages,
  );

  @override
  bool operator ==(Object other) =>
      other is HistoryFilter &&
      other.eventType == eventType &&
      setEquals(other.series, series) &&
      setEquals(other.qualities, qualities) &&
      setEquals(other.languages, languages);

  @override
  int get hashCode => Object.hash(
    eventType,
    Object.hashAllUnordered(series),
    Object.hashAllUnordered(qualities),
    Object.hashAllUnordered(languages),
  );
}

final class BlocklistFilter {
  const BlocklistFilter({this.series = const {}, this.protocols = const {}});

  final Set<ItemRef> series;

  final Set<DownloadProtocol> protocols;

  int get count =>
      [series.isNotEmpty, protocols.isNotEmpty].where((on) => on).length;

  bool get isEmpty => count == 0;

  BlocklistFilter copyWith({
    Set<ItemRef>? series,
    Set<DownloadProtocol>? protocols,
  }) => BlocklistFilter(
    series: series ?? this.series,
    protocols: protocols ?? this.protocols,
  );

  bool matches(BlocklistEntry entry) {
    if (series.isNotEmpty && !series.contains(entry.itemRef)) return false;
    if (protocols.isNotEmpty && !protocols.contains(entry.protocol)) {
      return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is BlocklistFilter &&
      setEquals(other.series, series) &&
      setEquals(other.protocols, protocols);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(series),
    Object.hashAllUnordered(protocols),
  );
}

typedef HistoryChoice = ({int id, String name});

typedef SeriesChoice = ({ItemRef ref, String name});

final class HistoryChoices {
  const HistoryChoices({
    this.series = const [],
    this.qualities = const [],
    this.languages = const [],
  });

  final List<SeriesChoice> series;

  final List<HistoryChoice> qualities;

  final List<HistoryChoice> languages;
}
