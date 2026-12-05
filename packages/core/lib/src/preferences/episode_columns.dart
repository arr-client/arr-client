enum EpisodeColumn {
  runtime,

  languages,

  codecs,

  releaseGroup,

  customFormats,

  size,

  path;

  static const defaults = {EpisodeColumn.size};

  static Set<EpisodeColumn> decode(String text) {
    final names = EpisodeColumn.values.asNameMap();
    return {
      for (final name in text.split(','))
        if (names[name] case final column?) column,
    };
  }

  static String encode(Set<EpisodeColumn> columns) => [
    for (final column in EpisodeColumn.values)
      if (columns.contains(column)) column.name,
  ].join(',');
}

abstract interface class EpisodeColumnsScope {
  Future<Set<EpisodeColumn>> read();

  Future<void> save(Set<EpisodeColumn> columns);
}
