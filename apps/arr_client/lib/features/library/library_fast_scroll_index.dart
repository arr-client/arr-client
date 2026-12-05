library;

import 'library_entry.dart';

const fastScrollMinimumItems = 30;

typedef FastScrollLabel = ({String shown, String spoken});

final class FastScrollBucket {
  const FastScrollBucket({
    required this.shown,
    required this.spoken,
    required this.first,
  });

  final String shown;

  final String spoken;

  final int first;
}

final class FastScrollIndex {
  const FastScrollIndex._(this.buckets, this.length);

  factory FastScrollIndex.build(
    List<LibraryEntry> entries,
    FastScrollLabel Function(LibraryEntry entry) labelOf,
  ) {
    final buckets = <FastScrollBucket>[];
    for (var i = 0; i < entries.length; i++) {
      final label = labelOf(entries[i]);
      if (buckets.isEmpty || buckets.last.shown != label.shown) {
        buckets.add(
          FastScrollBucket(shown: label.shown, spoken: label.spoken, first: i),
        );
      }
    }
    return FastScrollIndex._(List.unmodifiable(buckets), entries.length);
  }

  static const empty = FastScrollIndex._([], 0);

  final List<FastScrollBucket> buckets;

  final int length;

  bool get isUseful => length >= fastScrollMinimumItems && buckets.length >= 2;

  int bucketOfItem(int item) {
    var low = 0;
    var high = buckets.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (buckets[middle].first <= item) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  int bucketAtFraction(double fraction) {
    if (buckets.isEmpty) return 0;
    final position = fraction.clamp(0.0, 1.0) * (buckets.length - 1);
    return position.round();
  }

  int bucketAtScroll(double fraction) {
    if (buckets.isEmpty) return 0;
    return bucketOfItem((fraction.clamp(0.0, 1.0) * (length - 1)).round());
  }
}
