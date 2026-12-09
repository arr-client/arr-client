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

  int get attempts => queries + failedQueries;

  int get failures => failedQueries + failedGrabs;
}
