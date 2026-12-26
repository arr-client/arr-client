import '../../models/add_candidate.dart';
import '../service_result.dart';
import 'lookup_provider.dart';

final class ImportListMovieShelf {
  const ImportListMovieShelf({required this.movies, required this.inLibrary});

  final List<AddCandidate> movies;

  final int inLibrary;
}

abstract interface class ImportListMovies implements LookupProvider {
  ServiceResult<ImportListMovieShelf> importListMovies();
}
