import '../../models/client_summary.dart';
import '../service_result.dart';
import 'torrent_board_entry.dart';

abstract interface class TorrentClientOverview implements TorrentBoardEntry {
  ServiceResult<ClientSummary> summary();
}
