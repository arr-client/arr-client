final class QuotaUsage {
  const QuotaUsage({required this.used, this.limit, this.days, this.remaining});

  final int used;

  final int? limit;

  final int? days;

  final int? remaining;
}
