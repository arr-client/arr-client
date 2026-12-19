import 'quota.dart';

enum RequestScope { everyone, own }

enum RequestStateFilter { pending, processing, available, failed }

final class RequestCounts {
  const RequestCounts({
    required this.pending,
    required this.processing,
    required this.available,
    required this.declined,
    required this.failed,
  });

  final int pending;

  final int processing;

  final int available;

  final int declined;

  final int failed;

  int get total => pending + processing + available + declined + failed;
}

final class UnreachableServer {
  const UnreachableServer({required this.service, required this.name});

  final String service;

  final String name;
}

final class OpenIssues {
  const OpenIssues({required this.open, required this.scope});

  final int open;

  final RequestScope scope;
}

final class RequestBoard {
  const RequestBoard({
    required this.counts,
    required this.scope,
    this.unreachable = const [],
    this.quota,
    this.issues,
  });

  final RequestCounts counts;

  final RequestScope scope;

  final List<UnreachableServer> unreachable;

  final Quota? quota;

  final OpenIssues? issues;
}
