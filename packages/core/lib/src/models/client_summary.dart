const lowDiskSpaceBytes = 5 * 1024 * 1024 * 1024;

enum ClientConnection { connected, firewalled, disconnected, unknown }

final class ClientSummary {
  const ClientSummary({
    required this.downloading,
    required this.completed,
    required this.stalled,
    required this.paused,
    required this.errored,
    required this.total,
    required this.downSpeed,
    required this.upSpeed,
    required this.connection,
    this.downLimit,
    this.upLimit,
    this.freeSpace,
    this.allTimeDownloaded,
    this.allTimeUploaded,
    this.ratio,
  });

  final int downloading;

  final int completed;

  final int stalled;

  final int paused;

  final int errored;

  final int total;

  final int downSpeed;

  final int upSpeed;

  final int? downLimit;

  final int? upLimit;

  final ClientConnection connection;

  final int? freeSpace;

  final int? allTimeDownloaded;

  final int? allTimeUploaded;

  final double? ratio;

  bool get lowSpace => freeSpace != null && freeSpace! < lowDiskSpaceBytes;
}
