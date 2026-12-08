final class RootFolder {
  const RootFolder({
    required this.id,
    required this.path,
    required this.accessible,
    required this.unmappedCount,
    this.freeSpace,
  });

  final int id;

  final String path;

  final bool accessible;

  final int? freeSpace;

  final int? unmappedCount;
}
