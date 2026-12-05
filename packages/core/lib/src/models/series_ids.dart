final class SeriesIds {
  const SeriesIds({this.tvdb, this.tmdb, this.tvMaze, this.imdb});

  static final _imdb = RegExp(r'^tt\d{1,10}$');

  final int? tvdb;

  final int? tmdb;

  final int? tvMaze;

  final String? imdb;

  static String? imdbOf(Object? value) =>
      value is String && _imdb.hasMatch(value) ? value : null;
}
