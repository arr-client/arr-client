final class DiskSpace {
  const DiskSpace({
    required this.path,
    required this.free,
    required this.total,
  });

  final String path;

  final int free;

  final int total;
}
