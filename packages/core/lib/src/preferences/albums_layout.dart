enum AlbumsLayout {
  list,

  covers;

  static AlbumsLayout decode(String text) =>
      AlbumsLayout.values.asNameMap()[text] ?? AlbumsLayout.list;
}

abstract interface class AlbumsLayoutScope {
  Future<AlbumsLayout> read();

  Future<void> save(AlbumsLayout layout);
}
