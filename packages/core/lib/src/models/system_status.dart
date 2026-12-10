final class LinkedVersion {
  const LinkedVersion(this.name, this.version);

  final String name;

  final String version;
}

final class SystemStatus {
  const SystemStatus({
    required this.version,
    this.instanceName,
    this.branch,
    this.buildTime,
    this.startTime,
    this.mode,
    this.urlBase,
    this.runtimeName,
    this.runtimeVersion,
    this.osName,
    this.osVersion,
    this.databaseType,
    this.databaseVersion,
    this.migrationVersion,
    this.appDataPath,
    this.startupPath,
    this.packageVersion,
    this.packageAuthor,
    this.packageUpdateMechanism,
    this.isDocker = false,
    this.isContainerized = false,
    this.timeZone,
    this.linkedVersions = const [],
  });

  final String version;

  final String? instanceName;

  final String? branch;

  final DateTime? buildTime;

  final DateTime? startTime;

  final String? mode;

  final String? urlBase;

  final String? runtimeName;

  final String? runtimeVersion;

  final String? osName;

  final String? osVersion;

  final String? databaseType;

  final String? databaseVersion;

  final int? migrationVersion;

  final String? appDataPath;

  final String? startupPath;

  final String? packageVersion;

  final String? packageAuthor;

  final String? packageUpdateMechanism;

  final bool isDocker;

  final bool isContainerized;

  final String? timeZone;

  final List<LinkedVersion> linkedVersions;

  bool get runsInContainer => isDocker || isContainerized;

  Duration? uptime(DateTime now) {
    final started = startTime;
    if (started == null || started.isAfter(now)) return null;
    return now.difference(started);
  }
}
