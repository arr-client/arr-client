import '../../models/album_type_count.dart';
import '../service_result.dart';
import 'library_provider.dart';

abstract interface class AlbumTypeStatistics implements LibraryProvider {
  ServiceResult<List<AlbumTypeCount>> albumTypeCounts();
}
