import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

QueueItem _entry(
  TrackedState tracked, {
  QueueSeverity severity = QueueSeverity.ok,
  QueueStatus status = QueueStatus.downloading,
  List<String> messages = const [],
}) => QueueItem(
  id: 1,
  title: 'Release',
  status: status,
  trackedState: tracked,
  severity: severity,
  messages: messages,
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

  test('a download the client reports as warning with a message needs '
      'attention', () {
    for (final severity in [QueueSeverity.ok, QueueSeverity.warning]) {
      expect(
        QueueEffect.of(
          _entry(
            TrackedState.downloading,
            severity: severity,
            status: QueueStatus.warning,
            messages: ['The download is stalled with no connections'],
          ),
        ),
        QueueEffect.needsAttention,
        reason: '$severity',
      );
    }
  });

  test('a healthy or merely warned download is never flagged', () {
    for (final status in QueueStatus.values) {
      if (status == QueueStatus.warning) continue;
      expect(
        QueueEffect.of(
          _entry(TrackedState.downloading, status: status, messages: ['x']),
        ),
        QueueEffect.downloading,
        reason: '$status',
      );
    }
    expect(
      QueueEffect.of(
        _entry(TrackedState.downloading, status: QueueStatus.warning),
      ),
      QueueEffect.downloading,
    );
  });
}
