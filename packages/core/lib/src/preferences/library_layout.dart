enum LibraryLayout { grid, list, overview }

abstract interface class DiscoverLayoutScope {
  Future<LibraryLayout> read();

  Future<void> save(LibraryLayout layout);
}
