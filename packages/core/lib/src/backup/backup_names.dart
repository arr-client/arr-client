/// The numbered suffixes of names in use (contracts/backup-format.md).
library;

/// A record to be named: the name the file gives it and, if it replaces one,
/// the name that one has now.
typedef NamedRecord = ({String name, String? current});

/// The names the [records] will be saved with, in their order, none the same,
/// ignoring case, as another or as one of [taken].
///
/// A record that keeps its name has the first claim to it, then one that
/// replaces another, then a new one.
List<String> uniqueNames(List<NamedRecord> records, Iterable<String> taken) {
  final used = {for (final name in taken) name.toLowerCase()};
  // The next number to try after a stem, so that a file full of one name, or of
  // names that are shortened to one, does not take quadratic time.
  final next = <(int digits, String stem), int>{};

  String claim(String name) {
    if (used.add(name.toLowerCase())) return name;
    // By the digits of the number, which decide how much of the name is left:
    // all names with the same stem then have the same candidates.
    for (var digits = 1, first = 1; ; digits++, first *= 10) {
      // A name has at most 40 characters, counted in code points. The suffix
      // takes three besides the digits.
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
