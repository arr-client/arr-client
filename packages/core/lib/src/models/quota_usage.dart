final class QuotaUsage {
  const QuotaUsage({required this.used, this.limit, this.days});

  final int used;

  final int? limit;

  final int? days;
}
