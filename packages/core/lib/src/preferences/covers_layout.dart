enum CoversLayout {
  list,

  covers;

  static CoversLayout decode(String text) =>
      CoversLayout.values.asNameMap()[text] ?? CoversLayout.list;
}

abstract interface class CoversLayoutScope {
  Future<CoversLayout> read();

  Future<void> save(CoversLayout layout);
}
