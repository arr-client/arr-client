import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

IndexerStat _stat({int queries = 5, int ms = 100}) => IndexerStat(
  id: 1,
  name: 'a',
  queries: queries,
  grabs: 0,
  failedQueries: 0,
  failedGrabs: 0,
  averageResponseMs: ms,
);

void main() {
  test('pins the slow threshold at two seconds', () {
    expect(slowResponseMs, 2000);
    expect(_stat(ms: 1999).slow, isFalse);
    expect(_stat(ms: 2000).slow, isTrue);
    expect(_stat(queries: 0, ms: 5000).slow, isFalse);
  });

  test('the window is whole local days ending tomorrow', () {
    final window = indexerStatisticsWindow(DateTime(2026, 12, 16, 15, 30), 30);
    expect(window.from, DateTime(2026, 11, 16));
    expect(window.to, DateTime(2026, 12, 17));
  });

  test('the window crosses a month and a year', () {
    final window = indexerStatisticsWindow(DateTime(2027, 1, 5, 23, 59), 7);
    expect(window.from, DateTime(2026, 12, 29));
    expect(window.to, DateTime(2027, 1, 6));
  });
}
