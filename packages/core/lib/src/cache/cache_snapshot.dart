import 'cache_entry.dart';

final class CacheSnapshot {
  const CacheSnapshot({required this.entries, required this.fetchedAt});

  final List<CacheEntry> entries;

  final DateTime fetchedAt;
}
