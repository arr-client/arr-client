import 'quota_usage.dart';

final class Quota {
  const Quota({this.movies, this.series});

  final QuotaUsage? movies;

  final QuotaUsage? series;
}
