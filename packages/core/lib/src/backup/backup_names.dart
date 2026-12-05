library;

typedef NamedRecord = ({String name, String? current});

List<String> uniqueNames(List<NamedRecord> records, Iterable<String> taken) {
  final used = {for (final name in taken) name.toLowerCase()};
  final next = <(int digits, String stem), int>{};

  String claim(String name) {
    if (used.add(name.toLowerCase())) return name;
    for (var digits = 1, first = 1; ; digits++, first *= 10) {
      final stem = String.fromCharCodes(name.runes.take(40 - 3 - digits))
          .trimRight();
      final key = (digits, stem.toLowerCase());
      var number = next[key] ?? (first == 1 ? 2 : first);
      for (; number < first * 10; number++) {
        final candidate = '$stem ($number)';
        if (used.add(candidate.toLowerCase())) {
          next[key] = number + 1;
          return candidate;
        }
      }
      next[key] = number;
    }
  }

  int rank(NamedRecord record) => switch (record.current) {
    null => 2,
    final current when current.toLowerCase() == record.name.toLowerCase() => 0,
    _ => 1,
  };

  final names = List.filled(records.length, '');
  for (var pass = 0; pass <= 2; pass++) {
    for (final (index, record) in records.indexed) {
      if (rank(record) == pass) names[index] = claim(record.name);
    }
  }
  return names;
}
