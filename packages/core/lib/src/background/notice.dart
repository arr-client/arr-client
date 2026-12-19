import '../models/health_issue.dart';
import '../models/history_event.dart';
import '../models/item_ref.dart';
import '../models/media_request.dart';

sealed class Notice {
  const Notice({required this.instanceId});

  final String instanceId;
}

final class ImportedNotice extends Notice {
  const ImportedNotice({required super.instanceId, required this.event});

  final HistoryEvent event;
}

final class DownloadProblemNotice extends Notice {
  const DownloadProblemNotice({
    required super.instanceId,
    required this.title,
    this.itemRef,
    this.downloadId,
    this.subject,
    this.queueId,
  });

  final String title;

  final String? subject;

  final int? queueId;

  final ItemRef? itemRef;

  final String? downloadId;
}

final class HealthNotice extends Notice {
  const HealthNotice({required super.instanceId, required this.issue});

  final HealthIssue issue;
}

final class PendingRequestNotice extends Notice {
  const PendingRequestNotice({
    required super.instanceId,
    required this.request,
  });

  final MediaRequest request;
}

final class OwnRequestNotice extends Notice {
  const OwnRequestNotice({
    required super.instanceId,
    required this.request,
    required this.change,
  });

  final MediaRequest request;

  final RequestChange change;
}

final class FailedRequestNotice extends Notice {
  const FailedRequestNotice({required super.instanceId, required this.request});

  final MediaRequest request;
}

enum RequestChange { approved, declined, available, completed, partlyAvailable }

final class SummaryNotice extends Notice {
  const SummaryNotice({
    required super.instanceId,
    required this.count,
    this.troubleOnly = false,
  });

  final int count;

  final bool troubleOnly;
}
