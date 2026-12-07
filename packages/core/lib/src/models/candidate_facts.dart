import 'movie_status.dart';
import 'series_status.dart';

final class CandidateFacts {
  const CandidateFacts({
    this.network,
    this.seasonCount,
    this.genres = const [],
    this.status = SeriesStatus.unknown,
    this.rating,
    this.ratingSource,
    this.infoUrl,
    this.runtimeMinutes,
    this.studio,
    this.certification,
    this.movieStatus = MovieStatus.unknown,
  });

  final String? network;

  final int? seasonCount;

  final List<String> genres;

  final SeriesStatus status;

  final double? rating;

  final String? ratingSource;

  final Uri? infoUrl;

  final int? runtimeMinutes;

  final String? studio;

  final String? certification;

  final MovieStatus movieStatus;

  bool get isEmpty =>
      network == null &&
      seasonCount == null &&
      genres.isEmpty &&
      status == SeriesStatus.unknown &&
      rating == null &&
      infoUrl == null &&
      runtimeMinutes == null &&
      studio == null &&
      certification == null &&
      movieStatus == MovieStatus.unknown;
}
