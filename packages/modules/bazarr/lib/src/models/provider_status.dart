library;

import 'package:core/core.dart';

enum ProviderHealth { throttled, failing, unknown, good }

final class ProviderStatus {
  const ProviderStatus({
    required this.name,
    required this.health,
    this.reason,
    this.retry,
  });

  final String name;

  final ProviderHealth health;

  final String? reason;

  final String? retry;
}

final _reason = RegExp(r'^[A-Za-z][A-Za-z0-9_.]{0,59}$');

final _retry = RegExp(r'^(now|in [0-9a-z ,]{1,58})$');

String? _shaped(String value, RegExp shape) =>
    shape.hasMatch(value) ? value : null;

ProviderStatus providerStatus(JsonObject record) {
  final name = switch (record['name']) {
    final String name when name.trim().isNotEmpty => name,
    _ => throw const FormatException('A provider has no name'),
  };
  final status = switch (record['status']) {
    final String status => status.trim(),
    _ => '',
  };
  final waiting = switch (record['retry']) {
    final String retry => retry.trim(),
    _ => '',
  };
  if (status.isEmpty) {
    return ProviderStatus(name: name, health: ProviderHealth.unknown);
  }
  if (status.toLowerCase() == 'good') {
    return ProviderStatus(name: name, health: ProviderHealth.good);
  }
  final throttled = waiting.isNotEmpty && waiting != '-';
  return ProviderStatus(
    name: name,
    health: throttled ? ProviderHealth.throttled : ProviderHealth.failing,
    reason: _shaped(status, _reason),
    retry: throttled ? _shaped(waiting, _retry) : null,
  );
}

List<ProviderStatus> readProviderStatuses(Object? json) {
  final records = switch (json) {
    final JsonObject object when object['data'] is List<Object?> =>
      object['data']! as List<Object?>,
    _ => throw const FormatException('Not a list of providers'),
  };
  final statuses = [
    for (final record in records)
      providerStatus(switch (record) {
        final JsonObject object => object,
        _ => throw const FormatException('A provider is not an object'),
      }),
  ];
  return [
    for (final health in ProviderHealth.values)
      ...(statuses.where((status) => status.health == health).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()))),
  ];
}

SubtitleProviderCounts countProviders(List<ProviderStatus> statuses) {
  int of(ProviderHealth health) =>
      statuses.where((status) => status.health == health).length;
  return SubtitleProviderCounts(
    active: of(ProviderHealth.good),
    throttled: of(ProviderHealth.throttled),
    failing: of(ProviderHealth.failing),
    unknown: of(ProviderHealth.unknown),
  );
}
