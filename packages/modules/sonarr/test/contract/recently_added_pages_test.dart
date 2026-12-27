import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'overview_support.dart';
import 'support.dart';

Map<String, Object?> _copy(int index, DateTime at) => {
  ...byId(records('overview_history_since'), 6),
  'id': 10000 + index,
  'episodeId': 20000 + index,
  'date': at.toUtc().toIso8601String(),
};

FakeOverview _serving(int count, {required DateTime newest}) => FakeOverview()
  ..imports.clear()
  ..imports.addAll([
    for (var i = 0; i < count; i++)
      _copy(i, newest.subtract(Duration(minutes: i))),
  ]);

Future<RecentImports> _read(FakeOverview server) async {
  final items = await ok(Harness(server: server).calendar.recentlyAdded());
  return items as RecentImports;
}

void main() {
  final now = DateTime.now().toUtc();

  group('recently added of Sonarr over many pages', () {
    test('a short history is read in one page and is complete', () async {
      final server = _serving(30, newest: now);

      final recent = await _read(server);

      expect(recent, hasLength(30));
      expect(recent.coverage, ImportCoverage.complete);
      expect(server.asked('history'), hasLength(1));
      expect(recent.every((item) => item.parentRef == seriesRef(1)), isTrue);
    });

    test('a history of three pages is read whole and is complete', () async {
      final server = _serving(120, newest: now);

      final recent = await _read(server);

      expect(recent, hasLength(120));
      expect(recent.coverage, ImportCoverage.complete);
      expect(server.asked('history'), hasLength(3));
    });

    test('a history longer than five pages is capped, so a count is at '
        'least', () async {
      final server = _serving(300, newest: now);

      final recent = await _read(server);

      expect(recent, hasLength(250));
      expect(recent.coverage, ImportCoverage.capped);
      expect(recent.partial, isTrue);
      expect(server.asked('history'), hasLength(5));
    });

    test('exactly five full pages are not marked capped', () async {
      final server = _serving(250, newest: now);

      final recent = await _read(server);

      expect(recent, hasLength(250));
      expect(recent.coverage, ImportCoverage.complete);
    });

    test('imports older than the window end the read', () async {
      final server = _serving(
        60,
        newest: now.subtract(const Duration(days: 40)),
      );

      final recent = await _read(server);

      expect(recent.coverage, ImportCoverage.complete);
      expect(server.asked('history'), hasLength(1));
    });
  });
}
