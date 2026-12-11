import '../module_route.dart';
import 'download_progress_provider.dart';

abstract interface class TorrentBoardEntry implements DownloadProgressProvider {
  ModuleRoute get torrentsRoute;
}
