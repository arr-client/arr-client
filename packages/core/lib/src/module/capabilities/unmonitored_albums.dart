import '../../models/library_item.dart';
import '../service_result.dart';
import 'library_provider.dart';

abstract interface class UnmonitoredAlbums implements LibraryProvider {
  ServiceResult<List<Album>> unmonitoredAlbums();
}
