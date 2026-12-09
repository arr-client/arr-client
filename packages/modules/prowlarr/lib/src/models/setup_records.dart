library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import 'indexer_records.dart';

enum SyncLevel {
  disabled('disabled'),
  addOnly('addOnly'),
  fullSync('fullSync'),
  unknown('');

  const SyncLevel(this.wire);

  final String wire;

  static SyncLevel of(Object? wire) => values.firstWhere(
    (level) => level != unknown && level.wire == wire,
    orElse: () => unknown,
  );
}

@immutable
final class SyncedApplication {
  const SyncedApplication({
    required this.id,
    required this.name,
    required this.kind,
    required this.syncLevel,
    required this.enabled,
    required this.tagIds,
  });

  final int id;

  final String name;

  final String kind;

  final SyncLevel syncLevel;

  final bool enabled;

  final List<int> tagIds;
}

@immutable
final class ApplicationProblem {
  const ApplicationProblem({required this.message, required this.isError});

  final String message;

  final bool isError;

  bool names(
    SyncedApplication application,
    List<SyncedApplication> applications,
  ) {
    if (applications.any((other) => other.name.contains(', '))) return false;
    final same = applications.where((other) => other.name == application.name);
    if (same.length != 1 || application.name.isEmpty) return false;
    final colon = message.indexOf(': ');
    if (colon < 0) return false;
    return message.substring(colon + 2).split(', ').contains(application.name);
  }
}

@immutable
final class ProwlarrDownloadClient {
  const ProwlarrDownloadClient({
    required this.id,
    required this.name,
    required this.protocol,
    required this.enabled,
    required this.priority,
  });

  final int id;

  final String name;

  final DownloadProtocol protocol;

  final bool enabled;

  final int? priority;
}

@immutable
final class ProwlarrTag {
  const ProwlarrTag({
    required this.id,
    required this.label,
    required this.applicationIds,
    required this.indexerIds,
    required this.otherUses,
  });

  final int id;

  final String label;

  final List<int> applicationIds;

  final List<int> indexerIds;

  final int otherUses;

  bool get unused =>
      applicationIds.isEmpty && indexerIds.isEmpty && otherUses == 0;
}

const _applicationHealthSources = {
  'ApplicationStatusCheck',
  'ApplicationLongTermStatusCheck',
};

int _int(JsonObject record, String field) => switch (record[field]) {
  final int value => value,
  _ => throw const FormatException('A number is missing'),
};

String _text(JsonObject record, String field) => switch (record[field]) {
  final String value => value,
  _ => throw const FormatException('A text is missing'),
};

List<int> _ids(Object? value) => [
  if (value is List<Object?>)
    for (final id in value)
      if (id is int) id,
];

List<SyncedApplication> applicationRecords(Object? json) => [
  for (final record in objects(json))
    SyncedApplication(
      id: _int(record, 'id'),
      name: _text(record, 'name'),
      kind: switch ((record['implementationName'], record['implementation'])) {
        (final String name, _) when name.isNotEmpty => name,
        (_, final String name) => name,
        _ => '',
      },
      syncLevel: SyncLevel.of(record['syncLevel']),
      enabled: record['enable'] == true,
      tagIds: _ids(record['tags']),
    ),
];

List<ProwlarrDownloadClient> downloadClientRecords(Object? json) => [
  for (final record in objects(json))
    ProwlarrDownloadClient(
      id: _int(record, 'id'),
      name: _text(record, 'name'),
      protocol:
          DownloadProtocol.values.asNameMap()[record['protocol']] ??
          DownloadProtocol.unknown,
      enabled: record['enable'] == true,
      priority: record['priority'] is int ? record['priority'] as int : null,
    ),
];

List<ProwlarrTag> tagRecords(Object? json) => [
  for (final record in objects(json))
    ProwlarrTag(
      id: _int(record, 'id'),
      label: _text(record, 'label'),
      applicationIds: _ids(record['applicationIds']),
      indexerIds: _ids(record['indexerIds']),
      otherUses:
          _ids(record['notificationIds']).length +
          _ids(record['indexerProxyIds']).length,
    ),
];

List<ApplicationProblem> applicationProblemRecords(Object? json) => [
  for (final record in objects(json))
    if (_applicationHealthSources.contains(record['source']) &&
        record['message'] is String)
      ApplicationProblem(
        message: record['message']! as String,
        isError: record['type'] == 'error',
      ),
];
