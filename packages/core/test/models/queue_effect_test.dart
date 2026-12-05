import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

QueueItem _entry(
  TrackedState tracked, {
  QueueSeverity severity = QueueSeverity.ok,
  QueueStatus status = QueueStatus.downloading,
}) => QueueItem(
  id: 1,
  title: 'Release',
  status: status,
  trackedState: tracked,
  severity: severity,
  progress: 0.5,
  sizeLeft: 0,
  protocol: DownloadProtocol.torrent,
);

void main() {
  test('a transfer is downloading whatever its severity', () {
    for (final severity in QueueSeverity.values) {
      expect(
        QueueEffect.of(_entry(TrackedState.downloading, severity: severity)),
        QueueEffect.downloading,
        reason: '$severity',
      );
    }
  });

  test('blocked, failed and failing entries need attention', () {
    for (final tracked in [
      TrackedState.importBlocked,
      TrackedState.failedPending,
      TrackedState.failed,
    ]) {
      expect(QueueEffect.of(_entry(tracked)), QueueEffect.needsAttention);
    }
  });

  test('a pending import needs attention only with a warning or an error', () {
    expect(
      QueueEffect.of(
        _entry(TrackedState.importPending, severity: QueueSeverity.warning),
      ),
      QueueEffect.needsAttention,
    );
    expect(
      QueueEffect.of(
        _entry(TrackedState.importPending, severity: QueueSeverity.error),
      ),
      QueueEffect.needsAttention,
    );
    for (final severity in [QueueSeverity.ok, QueueSeverity.unknown]) {
      expect(
        QueueEffect.of(_entry(TrackedState.importPending, severity: severity)),
        QueueEffect.none,
        reason: '$severity',
      );
    }
  });
}
