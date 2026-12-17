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

final _productToken = RegExp(r'^([^\s/]+)/\S');

final _whitespace = RegExp(r'\s+');

String? indexerAppName(String? agent) {
  final text = (agent ?? '').replaceAll(_whitespace, ' ').trim();
  if (text.isEmpty) return null;
  final name = _productToken.firstMatch(text)?.group(1) ?? text;
  final runes = name.runes;
  return runes.length > appNameLongest
      ? String.fromCharCodes(runes.take(appNameLongest))
      : name;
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
