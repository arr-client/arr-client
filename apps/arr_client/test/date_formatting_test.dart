library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _own = RegExp(
  r'DateFormat\b|\.format(Full|Medium|Short)Date\b|\.formatTimeOfDay\b|'
  r'\.firstDayOfWeekIndex\b|\.formatCompactDate\b',
);

void main() {
  test('no screen formats a date or reads the week start itself', () {
    final root = Directory.current.parent.parent.path;
    final formatter = '$root/packages/ui/lib/src/format/';
    final offenders = <String>[];
    var scanned = 0;
    for (final entry in Directory(root).listSync(recursive: true)) {
      final path = entry.path;
      if (entry is! File || !path.endsWith('.dart')) continue;
      final relative = path.substring(root.length + 1);
      final skipped =
          !relative.contains('/lib/') ||
          relative.contains('/.') ||
          relative.contains('/generated/') ||
          path.startsWith(formatter);
      if (skipped) continue;
      scanned++;
      if (_own.hasMatch(entry.readAsStringSync())) offenders.add(relative);
    }

    expect(scanned, greaterThan(200));
    expect(offenders, isEmpty);
  });
}
