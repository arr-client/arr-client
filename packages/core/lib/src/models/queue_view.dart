import 'package:flutter/foundation.dart';

import 'download_protocol.dart';
import 'item_ref.dart';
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
    if (item.status == QueueStatus.warning ||
        item.severity == QueueSeverity.warning ||
        item.severity == QueueSeverity.error)
      warning,
  };
}

final class QueueAlerts {
  const QueueAlerts({this.warnings = 0, this.errors = 0});

  factory QueueAlerts.of(Iterable<QueueItem> items) {
    var warnings = 0;
    var errors = 0;
    for (final item in items) {
      switch (item.severity) {
        case QueueSeverity.warning:
          warnings++;
        case QueueSeverity.error:
          errors++;
        case QueueSeverity.ok || QueueSeverity.unknown:
          break;
      }
    }
    return QueueAlerts(warnings: warnings, errors: errors);
  }

  final int warnings;

  final int errors;

  int get count => warnings + errors;

  @override
  bool operator ==(Object other) =>
      other is QueueAlerts &&
      other.warnings == warnings &&
      other.errors == errors;

  @override
  int get hashCode => Object.hash(warnings, errors);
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
