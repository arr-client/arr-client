import 'series_ids.dart';

final class MovieIds {
  const MovieIds({this.tmdb, this.imdb, this.trailer});

  static final _trailer = RegExp(r'^[A-Za-z0-9_-]{11}$');

  final int? tmdb;

  final String? imdb;

  final String? trailer;

  static String? imdbOf(Object? value) => SeriesIds.imdbOf(value);

  static String? trailerOf(Object? value) =>
      value is String && _trailer.hasMatch(value) ? value : null;
}
