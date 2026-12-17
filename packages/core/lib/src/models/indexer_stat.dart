const slowResponseMs = 2000;

typedef IndexerStatisticsWindow = ({DateTime from, DateTime to});

IndexerStatisticsWindow indexerStatisticsWindow(DateTime now, int days) {
  final local = now.toLocal();
  return (
    from: DateTime(local.year, local.month, local.day - days),
    to: DateTime(local.year, local.month, local.day + 1),
  );
}

final class IndexerStat {
  const IndexerStat({
    required this.id,
    required this.name,
    required this.queries,
    required this.grabs,
    required this.failedQueries,
    required this.failedGrabs,
    required this.averageResponseMs,
  });

  final int id;

  final String name;

  final int queries;

  final int grabs;

  final int failedQueries;

  final int failedGrabs;

  final int averageResponseMs;

  int get failures => failedQueries + failedGrabs;

  bool get slow => queries > 0 && averageResponseMs >= slowResponseMs;
}

const appNameLongest = 40;

final _whitespace = RegExp(r'\s+');

final _plainName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9 ._-]*$');

final _hasLetter = RegExp(r'[A-Za-z]');

final _looksLikeSecret = RegExp(r'\d{6,}|[A-Za-z0-9]{16,}|\d+\.\d+\.\d+\.\d+');

String? indexerAppName(String? agent) {
  final text = (agent ?? '').replaceAll(_whitespace, ' ').trim();
  final slash = text.indexOf('/');
  final name = (slash < 0 ? text : text.substring(0, slash)).trim();
  if (name.isEmpty || name.length > appNameLongest) return null;
  if (!_plainName.hasMatch(name) || !_hasLetter.hasMatch(name)) return null;
  if (_looksLikeSecret.hasMatch(name)) return null;
  return name;
}

final class IndexerAppStat {
  const IndexerAppStat({
    required this.app,
    required this.queries,
    required this.grabs,
  });

  final String? app;

  final int queries;

  final int grabs;
}

final class IndexerReport {
  const IndexerReport({required this.indexers, required this.apps});

  final List<IndexerStat> indexers;

  final List<IndexerAppStat> apps;
}
