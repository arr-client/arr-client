final class LibrarySort {
  const LibrarySort({this.field = title, this.ascending = true});

  static const title = 'title';

  final String field;

  final bool ascending;

  @override
  bool operator ==(Object other) =>
      other is LibrarySort &&
      other.field == field &&
      other.ascending == ascending;

  @override
  int get hashCode => Object.hash(field, ascending);
}
