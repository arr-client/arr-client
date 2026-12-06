import 'package:arr_client/features/activity/queue/queue_labels.dart';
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
  test('queue rows read as the library rows do, from one rule', () {
    for (final tracked in TrackedState.values) {
      for (final severity in QueueSeverity.values) {
        final item = _entry(tracked, severity: severity);
        final state = queueItemState(item);
        switch (QueueEffect.of(item)) {
          case QueueEffect.downloading:
            expect(state, ItemState.downloading, reason: '$tracked $severity');
          case QueueEffect.needsAttention:
            expect(
              state,
              ItemState.needsAttention,
              reason: '$tracked $severity',
            );
          case QueueEffect.none:
            expect(
              state,
              isIn([ItemState.downloaded, ItemState.unmonitored]),
              reason: '$tracked $severity',
            );
        }
      }
    }
  });

  test('a downloading entry with a warning is still downloading', () {
    expect(
      queueItemState(
        _entry(TrackedState.downloading, severity: QueueSeverity.warning),
      ),
      ItemState.downloading,
    );
  });

  test('a stalled download with a client message needs attention', () {
    final stalled = _entry(
      TrackedState.downloading,
      status: QueueStatus.warning,
      messages: ['Stalled'],
    );

    expect(queueItemState(stalled), ItemState.needsAttention);
    expect(
      queueItemState(
        _entry(TrackedState.downloading, status: QueueStatus.warning),
      ),
      ItemState.downloading,
    );
  });

  test('unknown severity is not trouble', () {
    expect(
      queueItemState(
        _entry(TrackedState.downloading, severity: QueueSeverity.unknown),
      ),
      ItemState.downloading,
    );
  });

  test('a pending import without a warning is done transferring', () {
    expect(
      queueItemState(_entry(TrackedState.importPending)),
      ItemState.downloaded,
    );
    expect(
      queueItemState(
        _entry(TrackedState.importPending, severity: QueueSeverity.warning),
      ),
      ItemState.needsAttention,
    );
  });

  test('an ignored entry is grey', () {
    expect(queueItemState(_entry(TrackedState.ignored)), ItemState.unmonitored);
  });
}
