import '../../models/blocklist_entry.dart';
import '../../models/history_event.dart';
import '../../models/media_target.dart';
import '../../models/result_page.dart';
import '../capability.dart';
import '../service_result.dart';

abstract interface class HistoryProvider implements Capability {
  ServiceResult<ResultPage<HistoryEvent>> history({
    MediaTarget? target,
    int page = 1,
    bool withEpisodes = false,
  });

  ServiceResult<void> markFailed(int eventId);

  ServiceResult<List<HistoryEvent>> eventsSince(DateTime since);

  ServiceResult<List<HistoryEvent>> importsSince(DateTime since);

  ServiceResult<ResultPage<BlocklistEntry>> blocklist({int page = 1});

  ServiceResult<void> unblock(List<int> entryIds);
}
