import 'package:flutter/foundation.dart';

import 'download_protocol.dart';
import 'item_ref.dart';
import 'queue_effect.dart';
import 'queue_item.dart';
import 'queue_severity.dart';
import 'queue_status.dart';
import 'tracked_state.dart';

enum QueueSort { added, progress, timeLeft, title, size, series }

enum QueueStatusFilter {
  downloading,
  paused,
  queued,
  importPending,
  failed,
  warning;

  static Set<QueueStatusFilter> of(QueueItem item) => {
    if (item.status == QueueStatus.downloading &&
        item.trackedState == TrackedState.downloading)
      downloading,
    if (item.status == QueueStatus.paused) paused,
    if (item.status == QueueStatus.queued) queued,
    if (item.trackedState == TrackedState.importPending ||
        item.trackedState == TrackedState.importBlocked)
      importPending,
    if (item.status == QueueStatus.failed ||
        item.trackedState == TrackedState.failed ||
        item.trackedState == TrackedState.failedPending)
      failed,
    if (QueueEffect.of(item) == QueueEffect.needsAttention) warning,
  };
}

final class AlertMark {
  const AlertMark({
    required this.instanceId,
    required this.itemId,
    required this.state,
  });

  factory AlertMark.of(String instanceId, QueueItem item) => AlertMark(
    instanceId: instanceId,
    itemId: item.id,
    state:
        '${QueueEffect.severityOf(item).name}/${item.trackedState.name}/'
        '${item.status.name}',
  );

  final String instanceId;

  final int itemId;

  final String state;

  @override
  bool operator ==(Object other) =>
      other is AlertMark &&
      other.instanceId == instanceId &&
      other.itemId == itemId &&
      other.state == state;

  @override
  int get hashCode => Object.hash(instanceId, itemId, state);
}

final class QueueAlerts {
  const QueueAlerts({this.warnings = 0, this.errors = 0, this.seen = 0});

  factory QueueAlerts.of(
    Iterable<QueueItem> items, {
    String instanceId = '',
    Set<AlertMark> seen = const {},
  }) => QueueAlerts.ofQueues({instanceId: items}, seen: seen);

  factory QueueAlerts.ofQueues(
    Map<String, Iterable<QueueItem>> queues, {
    Set<AlertMark> seen = const {},
  }) {
    var warnings = 0;
    var errors = 0;
    var hidden = 0;
    for (final MapEntry(key: instanceId, value: items) in queues.entries) {
      for (final item in items) {
        if (QueueEffect.of(item) != QueueEffect.needsAttention) continue;
        if (seen.contains(AlertMark.of(instanceId, item))) {
          hidden++;
        } else if (QueueEffect.severityOf(item) == QueueSeverity.error) {
          errors++;
        } else {
          warnings++;
        }
      }
    }
    return QueueAlerts(warnings: warnings, errors: errors, seen: hidden);
  }

  static Set<AlertMark> marksOf(Map<String, Iterable<QueueItem>> queues) => {
    for (final MapEntry(key: instanceId, value: items) in queues.entries)
      for (final item in items)
        if (QueueEffect.of(item) == QueueEffect.needsAttention)
          AlertMark.of(instanceId, item),
  };

  final int warnings;

  final int errors;

  final int seen;

  int get count => warnings + errors;

  @override
  bool operator ==(Object other) =>
      other is QueueAlerts &&
      other.warnings == warnings &&
      other.errors == errors &&
      other.seen == seen;

  @override
  int get hashCode => Object.hash(warnings, errors, seen);
}

final class QueueTally {
  const QueueTally({
    this.downloading = 0,
    this.waiting = 0,
    this.warnings = 0,
    this.errors = 0,
    this.seen = 0,
  });

  factory QueueTally.of(
    Iterable<QueueItem> items, {
    String instanceId = '',
    Set<AlertMark> seen = const {},
  }) {
    var downloading = 0;
    var waiting = 0;
    for (final item in items) {
      switch (QueueEffect.of(item)) {
        case QueueEffect.needsAttention:
          break;
        case QueueEffect.downloading:
          switch (item.status) {
            case QueueStatus.queued ||
                QueueStatus.paused ||
                QueueStatus.delayed:
              waiting++;
            default:
              downloading++;
          }
        case QueueEffect.none:
          if (item.trackedState == TrackedState.importPending) waiting++;
      }
    }
    final alerts = QueueAlerts.of(items, instanceId: instanceId, seen: seen);
    return QueueTally(
      downloading: downloading,
      waiting: waiting,
      warnings: alerts.warnings,
      errors: alerts.errors,
      seen: alerts.seen,
    );
  }

  final int downloading;

  final int waiting;

  final int warnings;

  final int errors;

  final int seen;

  int get attention => warnings + errors;

  @override
  bool operator ==(Object other) =>
      other is QueueTally &&
      other.downloading == downloading &&
      other.waiting == waiting &&
      other.warnings == warnings &&
      other.errors == errors &&
      other.seen == seen;

  @override
  int get hashCode => Object.hash(downloading, waiting, warnings, errors, seen);
}

final class QueueFilter {
  const QueueFilter({
    this.series = const {},
    this.qualities = const {},
    this.languages = const {},
    this.protocols = const {},
    this.statuses = const {},
    this.includeUnknownSeries = true,
  });

  final Set<ItemRef> series;

  final Set<String> qualities;

  final Set<String> languages;

  final Set<DownloadProtocol> protocols;

  final Set<QueueStatusFilter> statuses;

  final bool includeUnknownSeries;

  int get count => [
    series.isNotEmpty,
    qualities.isNotEmpty,
    languages.isNotEmpty,
    protocols.isNotEmpty,
    statuses.isNotEmpty,
    !includeUnknownSeries,
  ].where((on) => on).length;

  bool get isEmpty => count == 0;

  QueueFilter copyWith({
    Set<ItemRef>? series,
    Set<String>? qualities,
    Set<String>? languages,
    Set<DownloadProtocol>? protocols,
    Set<QueueStatusFilter>? statuses,
    bool? includeUnknownSeries,
  }) => QueueFilter(
    series: series ?? this.series,
    qualities: qualities ?? this.qualities,
    languages: languages ?? this.languages,
    protocols: protocols ?? this.protocols,
    statuses: statuses ?? this.statuses,
    includeUnknownSeries: includeUnknownSeries ?? this.includeUnknownSeries,
  );

  bool matches(QueueItem item) {
    if (!includeUnknownSeries && item.parent == null) return false;
    if (series.isNotEmpty && !series.contains(item.parent)) return false;
    if (qualities.isNotEmpty && !qualities.contains(item.quality?.name)) {
      return false;
    }
    if (languages.isNotEmpty &&
        !(item.details?.languages.any(languages.contains) ?? false)) {
      return false;
    }
    if (protocols.isNotEmpty && !protocols.contains(item.protocol)) {
      return false;
    }
    if (statuses.isNotEmpty &&
        QueueStatusFilter.of(item).intersection(statuses).isEmpty) {
      return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is QueueFilter &&
      setEquals(other.series, series) &&
      setEquals(other.qualities, qualities) &&
      setEquals(other.languages, languages) &&
      setEquals(other.protocols, protocols) &&
      setEquals(other.statuses, statuses) &&
      other.includeUnknownSeries == includeUnknownSeries;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(series),
    Object.hashAllUnordered(qualities),
    Object.hashAllUnordered(languages),
    Object.hashAllUnordered(protocols),
    Object.hashAllUnordered(statuses),
    includeUnknownSeries,
  );
}

final class QueueChoices {
  const QueueChoices({
    this.series = const {},
    this.qualities = const [],
    this.languages = const [],
    this.protocols = const [],
  });

  factory QueueChoices.of(Iterable<QueueItem> items) {
    final series = <ItemRef, String>{};
    final qualities = <String>{};
    final languages = <String>{};
    final protocols = <DownloadProtocol>{};
    for (final item in items) {
      if (item.parent case final parent?) {
        final title = item.details?.seriesTitle ?? '';
        if (title.isNotEmpty || !series.containsKey(parent)) {
          series[parent] = title;
        }
      }
      if (item.quality case final quality?) qualities.add(quality.name);
      languages.addAll(item.details?.languages ?? const []);
      if (item.protocol != DownloadProtocol.unknown) {
        protocols.add(item.protocol);
      }
    }
    int byName(String a, String b) =>
        a.toLowerCase().compareTo(b.toLowerCase());
    return QueueChoices(
      series: series,
      qualities: qualities.toList()..sort(byName),
      languages: languages.toList()..sort(byName),
      protocols: protocols.toList()..sort((a, b) => a.index - b.index),
    );
  }

  final Map<ItemRef, String> series;

  final List<String> qualities;

  final List<String> languages;

  final List<DownloadProtocol> protocols;
}

final class QueueView {
  const QueueView({
    this.sort = QueueSort.added,
    this.ascending = false,
    this.filter = const QueueFilter(),
  });

  final QueueSort sort;

  final bool ascending;

  final QueueFilter filter;

  QueueView copyWith({QueueSort? sort, bool? ascending, QueueFilter? filter}) =>
      QueueView(
        sort: sort ?? this.sort,
        ascending: ascending ?? this.ascending,
        filter: filter ?? this.filter,
      );

  List<T> apply<T>(Iterable<T> rows, QueueItem Function(T row) item) {
    final kept = [
      for (final row in rows)
        if (filter.matches(item(row))) row,
    ];
    final indexed = [for (var i = 0; i < kept.length; i++) (i, kept[i])];
    indexed.sort((a, b) {
      final byKey = _compare(item(a.$2), item(b.$2));
      return byKey != 0 ? byKey : a.$1 - b.$1;
    });
    return [for (final (_, row) in indexed) row];
  }

  int _compare(QueueItem a, QueueItem b) {
    int nullsLast<V extends Comparable<Object>>(V? x, V? y) {
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      final result = x.compareTo(y);
      return ascending ? result : -result;
    }

    return switch (sort) {
      QueueSort.added => nullsLast(a.details?.added, b.details?.added),
      QueueSort.progress => nullsLast(a.progress, b.progress),
      QueueSort.timeLeft => nullsLast(a.eta, b.eta),
      QueueSort.title => nullsLast(
        a.title.toLowerCase(),
        b.title.toLowerCase(),
      ),
      QueueSort.size => nullsLast(a.size, b.size),
      QueueSort.series => nullsLast(
        a.details?.seriesTitle?.toLowerCase(),
        b.details?.seriesTitle?.toLowerCase(),
      ),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is QueueView &&
      other.sort == sort &&
      other.ascending == ascending &&
      other.filter == filter;

  @override
  int get hashCode => Object.hash(sort, ascending, filter);
}
