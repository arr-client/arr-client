final class UnmappedFolder {
  const UnmappedFolder({
    required this.name,
    required this.path,
    required this.relativePath,
  });

  final String name;

  final String path;

  final String relativePath;
}

final class ImportRoot {
  const ImportRoot({
    required this.id,
    required this.path,
    required this.accessible,
    required this.folders,
    this.freeSpace,
  });

  final int id;

  final String path;

  final bool accessible;

  final int? freeSpace;

  final List<UnmappedFolder> folders;
}
