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
