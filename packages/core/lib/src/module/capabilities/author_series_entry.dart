import '../../models/book_series.dart';
import '../../models/item_ref.dart';
import '../service_result.dart';
import 'library_provider.dart';

abstract interface class AuthorSeriesEntry implements LibraryProvider {
  ServiceResult<List<BookSeries>> seriesOfAuthor(ItemRef author);
}
