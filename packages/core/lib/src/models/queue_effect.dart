import 'queue_item.dart';
import 'queue_severity.dart';
import 'queue_status.dart';
import 'tracked_state.dart';

enum QueueEffect {
  none,

  needsAttention,

  downloading;

  static QueueEffect of(QueueItem item) => switch (item.trackedState) {
    TrackedState.importBlocked ||
    TrackedState.failedPending ||
    TrackedState.failed => needsAttention,
    TrackedState.downloading ||
    TrackedState.unknown when _stuck(item) => needsAttention,
    TrackedState.importing when _clientFailed(item.status) => needsAttention,
    TrackedState.importPending when _warned(item.severity) => needsAttention,
    TrackedState.importPending ||
    TrackedState.imported ||
    TrackedState.ignored => none,
    TrackedState.downloading ||
    TrackedState.importing ||
    TrackedState.unknown => downloading,
  };

  static QueueSeverity severityOf(QueueItem item) {
    if (of(item) != needsAttention) return item.severity;
    final failing =
        item.status == QueueStatus.failed &&
        (item.trackedState == TrackedState.downloading ||
            item.trackedState == TrackedState.unknown ||
            item.trackedState == TrackedState.importing);
    final failed =
        item.trackedState == TrackedState.failed ||
        item.trackedState == TrackedState.failedPending;
    if (failing || failed) return QueueSeverity.error;
    return switch (item.severity) {
      QueueSeverity.ok || QueueSeverity.unknown => QueueSeverity.warning,
      final shown => shown,
    };
  }

  static bool _clientFailed(QueueStatus status) =>
      status == QueueStatus.failed ||
      status == QueueStatus.downloadClientUnavailable;

  static bool _stuck(QueueItem item) =>
      _clientFailed(item.status) ||
      switch (item.status) {
        QueueStatus.warning => item.messages.isNotEmpty,
        _ => false,
      } ||
      (_warned(item.severity) && item.messages.isNotEmpty);

  static bool _warned(QueueSeverity severity) =>
      severity == QueueSeverity.warning || severity == QueueSeverity.error;

  static QueueEffect ofAll(Iterable<QueueItem> items) =>
      items.fold(none, (strongest, item) {
        final effect = of(item);
        return effect.index > strongest.index ? effect : strongest;
      });

  static Map<int, QueueEffect> byId(
    List<QueueItem> queue,
    int? Function(QueueItem item) key,
  ) {
    final effects = <int, QueueEffect>{};
    for (final item in queue) {
      final id = key(item);
      if (id == null) continue;
      final effect = of(item);
      if (effect.index > (effects[id]?.index ?? 0)) effects[id] = effect;
    }
    return effects;
  }
}
