final class Cached<T> {
  const Cached(this.value, {required this.fetchedAt});

  final T value;

  final DateTime fetchedAt;
}
