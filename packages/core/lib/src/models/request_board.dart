import 'quota.dart';

enum RequestScope { everyone, own }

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

final class RequestBoard {
  const RequestBoard({
    required this.counts,
    required this.scope,
    this.unreachable = const [],
    this.quota,
  });

  final RequestCounts counts;

  final RequestScope scope;

  final List<UnreachableServer> unreachable;

  final Quota? quota;
}
