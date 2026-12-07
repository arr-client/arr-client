library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every category has the label it always showed', () {
    expect(
      {for (final c in ModuleCategory.values) c: c.label},
      {
        ModuleCategory.movies: 'Movies',
        ModuleCategory.series: 'Series',
        ModuleCategory.music: 'Music',
        ModuleCategory.books: 'Books',
        ModuleCategory.indexers: 'Indexer search',
        ModuleCategory.subtitles: 'Subtitles',
        ModuleCategory.requests: 'Requests',
        ModuleCategory.downloadClient: 'Download progress',
      },
    );
  });

  test('only subtitles link, and only movies and series are targets', () {
    expect(ModuleCategory.values.where((c) => c.linksToTargets), [
      ModuleCategory.subtitles,
    ]);
    expect(ModuleCategory.values.where((c) => c.isLinkTarget), [
      ModuleCategory.movies,
      ModuleCategory.series,
    ]);
  });
}
