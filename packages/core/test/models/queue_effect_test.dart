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

  test('a download the client or Sonarr marks as failed or unreachable '
      'needs attention', () {
    for (final status in [
      QueueStatus.failed,
      QueueStatus.downloadClientUnavailable,
    ]) {
      for (final tracked in [TrackedState.downloading, TrackedState.unknown]) {
        expect(
          QueueEffect.of(_entry(tracked, status: status)),
          QueueEffect.needsAttention,
          reason: '$tracked $status',
        );
      }
    }
  });

  test('a failed or unreachable entry that is importing needs attention', () {
    for (final status in [
      QueueStatus.failed,
      QueueStatus.downloadClientUnavailable,
    ]) {
      expect(
        QueueEffect.of(_entry(TrackedState.importing, status: status)),
        QueueEffect.needsAttention,
        reason: '$status',
      );
    }
    expect(
      QueueEffect.severityOf(
        _entry(TrackedState.importing, status: QueueStatus.failed),
      ),
      QueueSeverity.error,
    );
    expect(
      QueueEffect.of(
        _entry(
          TrackedState.importing,
          status: QueueStatus.warning,
          messages: ['x'],
        ),
      ),
      QueueEffect.downloading,
    );
    for (final status in [QueueStatus.completed, QueueStatus.downloading]) {
      expect(
        QueueEffect.of(_entry(TrackedState.importing, status: status)),
        QueueEffect.downloading,
        reason: '$status',
      );
    }
    expect(
      QueueAlerts.of([
        _entry(TrackedState.importing, status: QueueStatus.failed),
      ]),
      const QueueAlerts(warnings: 0, errors: 1),
    );
  });

  test('a download Sonarr warns about, with its messages, will not import', () {
    for (final severity in [QueueSeverity.warning, QueueSeverity.error]) {
      expect(
        QueueEffect.of(
          _entry(
            TrackedState.downloading,
            severity: severity,
            messages: ['Unable to parse episodes from title'],
          ),
        ),
        QueueEffect.needsAttention,
        reason: '$severity',
      );
      expect(
        QueueEffect.of(_entry(TrackedState.downloading, severity: severity)),
        QueueEffect.downloading,
        reason: 'no messages $severity',
      );
    }
  });

  test('a healthy download is never flagged, whatever it says', () {
    for (final status in [
      QueueStatus.queued,
      QueueStatus.paused,
      QueueStatus.downloading,
      QueueStatus.delayed,
      QueueStatus.completed,
      QueueStatus.fallback,
      QueueStatus.unknown,
    ]) {
      for (final severity in [QueueSeverity.ok, QueueSeverity.unknown]) {
        expect(
          QueueEffect.of(
            _entry(
              TrackedState.downloading,
              status: status,
              severity: severity,
              messages: ['x'],
            ),
          ),
          QueueEffect.downloading,
          reason: '$status $severity',
        );
      }
    }
    expect(
      QueueEffect.of(
        _entry(TrackedState.downloading, status: QueueStatus.warning),
      ),
      QueueEffect.downloading,
    );
  });

  test(
    'the severity shown is one thing for the row, the page and the badge',
    () {
      QueueSeverity shown(QueueItem item) => QueueEffect.severityOf(item);

      for (final severity in QueueSeverity.values) {
        for (final tracked in [
          TrackedState.downloading,
          TrackedState.unknown,
        ]) {
          expect(
            shown(
              _entry(tracked, status: QueueStatus.failed, severity: severity),
            ),
            QueueSeverity.error,
            reason: 'failed $tracked $severity',
          );
        }
      }
      for (final severity in [QueueSeverity.ok, QueueSeverity.unknown]) {
        expect(
          shown(
            _entry(
              TrackedState.downloading,
              status: QueueStatus.warning,
              severity: severity,
              messages: ['Stalled'],
            ),
          ),
          QueueSeverity.warning,
          reason: '$severity',
        );
      }
      for (final tracked in [TrackedState.failed, TrackedState.failedPending]) {
        for (final severity in QueueSeverity.values) {
          expect(
            shown(_entry(tracked, severity: severity)),
            QueueSeverity.error,
            reason: '$tracked $severity',
          );
        }
      }
      expect(
        shown(
          _entry(TrackedState.downloading, severity: QueueSeverity.unknown),
        ),
        QueueSeverity.unknown,
      );
      expect(
        shown(
          _entry(TrackedState.importBlocked, severity: QueueSeverity.error),
        ),
        QueueSeverity.error,
      );
    },
  );

  test('the badge counts a failed download as an error', () {
    final alerts = QueueAlerts.of([
      _entry(TrackedState.downloading, status: QueueStatus.failed),
      _entry(
        TrackedState.downloading,
        status: QueueStatus.warning,
        messages: ['Stalled'],
      ),
      _entry(TrackedState.downloading),
    ]);

    expect(alerts, const QueueAlerts(warnings: 1, errors: 1));
  });
}
