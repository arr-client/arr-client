import 'package:core/core.dart';

import 'client_progress_controller.dart';
import 'client_progress_lines.dart';
import 'queue_controller.dart';

ClientProgressLines? clientLinesFor(
  ClientProgressState clients,
  InstanceQueue queue,
  QueueItem item,
) {
  final matched = clients.match(item);
  if (matched == null) return null;
  return ClientProgressLines(
    progress: matched,
    client: clients.nameOf(matched.instanceId),
    wholeDownload: queue.goingWith(item).length > 1,
  );
}
