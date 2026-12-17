library;

import 'package:arr_client/features/home/attention_data.dart';
import 'package:flutter_test/flutter_test.dart';

AttentionInput _input(
  String name, {
  AttentionLink link = AttentionLink.online,
  bool loading = false,
  bool readFailed = false,
  int healthErrors = 0,
  int healthWarnings = 0,
  int queueErrors = 0,
  int queueWarnings = 0,
  int pendingRequests = 0,
  String? requestsLocation,
  int erroredTorrents = 0,
  DateTime? readAt,
}) => AttentionInput(
  instanceId: 'id-$name',
  name: name,
  link: link,
  loading: loading,
  readFailed: readFailed,
  healthErrors: healthErrors,
  healthWarnings: healthWarnings,
  queueErrors: queueErrors,
  queueWarnings: queueWarnings,
  pendingRequests: pendingRequests,
  requestsLocation: requestsLocation,
  erroredTorrents: erroredTorrents,
  readAt: readAt,
);

void main() {
  test('is clear only when every service was read and nothing is wrong', () {
    final report = attentionReport([_input('Films'), _input('Shows')]);

    expect(report.rows, isEmpty);
    expect(report.clear, isTrue);
    expect(report.checking, isFalse);
    expect(report.hidden, isFalse);
  });

  test('is hidden when there is no service to look at', () {
    final report = attentionReport(const []);

    expect(report.hidden, isTrue);
    expect(report.clear, isFalse);
    expect(report.checking, isFalse);
  });

  test('is checking, never clear, while a service is still being read', () {
    for (final waiting in [
      _input('Shows', loading: true),
      _input('Shows', link: AttentionLink.checking),
    ]) {
      final report = attentionReport([_input('Films'), waiting]);

      expect(report.checking, isTrue);
      expect(report.clear, isFalse);
    }
  });

  test('a service that failed a read is a row, never clear', () {
    final report = attentionReport([
      _input('Films'),
      _input('Shows', readFailed: true),
    ]);

    expect(report.clear, isFalse);
    expect(report.rows.single.kind, AttentionKind.notRead);
    expect(report.rows.single.severity, AttentionSeverity.warning);
    expect(report.rows.single.instanceId, 'id-Shows');
  });

  test('tells a service out of reach from one that is signed out', () {
    final report = attentionReport([
      _input('Attic', link: AttentionLink.offline, readFailed: true),
      _input('Cellar', link: AttentionLink.signedOut, healthErrors: 4),
    ]);

    expect(
      [for (final row in report.rows) (row.kind, row.target, row.instanceId)],
      [
        (AttentionKind.unreachable, AttentionTarget.servicePage, 'id-Attic'),
        (AttentionKind.signedOut, AttentionTarget.signIn, 'id-Cellar'),
      ],
    );
  });

  test('a failed read of one service leaves the others in the band', () {
    final report = attentionReport([
      _input('Attic', link: AttentionLink.offline),
      _input('Films', healthErrors: 2),
      _input('Shows', readFailed: true, healthWarnings: 1),
    ]);

    expect(report.rows.map((row) => row.kind), [
      AttentionKind.unreachable,
      AttentionKind.healthErrors,
      AttentionKind.notRead,
      AttentionKind.healthWarnings,
    ]);
  });

  test('counts each cause as the screen it opens shows it', () {
    final report = attentionReport([
      _input('Films', healthErrors: 2, healthWarnings: 3),
      _input(
        'Requests',
        pendingRequests: 4,
        requestsLocation: '/seerr/requests',
      ),
      _input('Torrents', erroredTorrents: 5),
    ]);
    final byKind = {for (final row in report.rows) row.kind: row};

    expect(byKind[AttentionKind.healthErrors]!.count, 2);
    expect(
      byKind[AttentionKind.healthErrors]!.target,
      AttentionTarget.servicePage,
    );
    expect(byKind[AttentionKind.healthWarnings]!.count, 3);
    expect(byKind[AttentionKind.requests]!.count, 4);
    expect(byKind[AttentionKind.requests]!.target, AttentionTarget.requests);
    expect(byKind[AttentionKind.requests]!.location, '/seerr/requests');
    expect(byKind[AttentionKind.torrentErrors]!.count, 5);
    expect(byKind[AttentionKind.torrentErrors]!.instanceId, 'id-Torrents');
    expect(
      byKind[AttentionKind.torrentErrors]!.target,
      AttentionTarget.servicePage,
    );
  });

  test('requests without a list of their own open the service page', () {
    final report = attentionReport([_input('Seerr', pendingRequests: 2)]);

    expect(report.rows.single.target, AttentionTarget.servicePage);
    expect(report.rows.single.location, isNull);
  });

  test('the queues of all services are one row that opens the one list', () {
    final report = attentionReport([
      _input('Shows', queueWarnings: 2),
      _input('Films', queueWarnings: 1),
      _input('Music'),
    ]);
    final row = report.rows.single;

    expect(row.kind, AttentionKind.queue);
    expect(row.target, AttentionTarget.queue);
    expect(row.count, 3);
    expect(row.names, ['Films', 'Shows']);
    expect(row.severity, AttentionSeverity.warning);
  });

  test('a failed download makes the queue row red', () {
    final report = attentionReport([
      _input('Films', queueWarnings: 1),
      _input('Shows', queueErrors: 1),
    ]);

    expect(report.rows.single.severity, AttentionSeverity.error);
    expect(report.rows.single.count, 2);
  });

  test('sorts red before orange, then by name, the same on every run', () {
    final inputs = [
      _input('Zed', healthWarnings: 1),
      _input('beta', healthErrors: 1),
      _input('Alpha', healthWarnings: 1),
      _input('Gamma', healthErrors: 1),
      _input('Delta', link: AttentionLink.signedOut),
    ];
    final first = attentionReport(inputs);
    final second = attentionReport(inputs.reversed.toList());

    List<String> order(AttentionReport report) => [
      for (final row in report.rows) '${row.kind.name} ${row.names.join()}',
    ];
    expect(order(first), [
      'healthErrors beta',
      'signedOut Delta',
      'healthErrors Gamma',
      'healthWarnings Alpha',
      'healthWarnings Zed',
    ]);
    expect(order(second), order(first));
  });

  test('the time of the last read is the newest of the services', () {
    final report = attentionReport([
      _input('Films', readAt: DateTime(2026, 12, 16, 9)),
      _input('Shows', readAt: DateTime(2026, 12, 16, 11)),
      _input('Music'),
    ]);

    expect(report.readAt, DateTime(2026, 12, 16, 11));
  });
}
