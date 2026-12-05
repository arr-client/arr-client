final class ServerUpdate {
  const ServerUpdate({
    required this.version,
    required this.installed,
    required this.latest,
    this.branch,
    this.releasedAt,
    this.installedOn,
    this.added = const [],
    this.fixed = const [],
  });

  final String version;

  final bool installed;

  final bool latest;

  final String? branch;

  final DateTime? releasedAt;

  final DateTime? installedOn;

  final List<String> added;

  final List<String> fixed;

  bool get hasChanges => added.isNotEmpty || fixed.isNotEmpty;
}

enum UpdateAvailability { upToDate, available, unknown }

UpdateAvailability updateAvailability(List<ServerUpdate> updates) {
  ServerUpdate? latest;
  for (final update in updates) {
    if (update.latest) latest = update;
  }
  if (latest == null) return UpdateAvailability.unknown;
  if (latest.installed) return UpdateAvailability.upToDate;
  return UpdateAvailability.available;
}
