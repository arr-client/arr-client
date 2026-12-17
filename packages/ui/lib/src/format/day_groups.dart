library;

sealed class DayEntry<T> {
  const DayEntry();
}

final class DayStart<T> extends DayEntry<T> {
  const DayStart({
    required this.day,
    required this.count,
    required this.flagged,
  });

  final DateTime? day;

  final int count;

  final int flagged;
}

final class DayRow<T> extends DayEntry<T> {
  const DayRow(this.item, {required this.day});

  final T item;

  final DateTime? day;
}

DateTime localDayOf(DateTime instant) {
  final local = instant.toLocal();
  return DateTime(local.year, local.month, local.day);
}

List<DayEntry<T>> dayEntries<T>(
  List<T> items, {
  required DateTime? Function(T item) dateOf,
  bool Function(T item)? flagged,
  DateTime Function(DateTime instant) dayOf = localDayOf,
}) {
  final days = [
    for (final item in items)
      switch (dateOf(item)) {
        final date? => dayOf(date),
        null => null,
      },
  ];
  final entries = <DayEntry<T>>[];
  var start = 0;
  while (start < items.length) {
    var end = start + 1;
    while (end < items.length && days[end] == days[start]) {
      end++;
    }
    entries.add(
      DayStart<T>(
        day: days[start],
        count: end - start,
        flagged: flagged == null
            ? 0
            : items.sublist(start, end).where(flagged).length,
      ),
    );
    for (var index = start; index < end; index++) {
      entries.add(DayRow<T>(items[index], day: days[index]));
    }
    start = end;
  }
  return entries;
}
