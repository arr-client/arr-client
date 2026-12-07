library;

import 'dart:ui';

import 'package:arr_client/features/onboarding/category_label.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final strings = lookupAppLocalizations(const Locale('en'));

  test('every category has a label without an edit in the app', () {
    for (final category in ModuleCategory.values) {
      expect(categoryLabel(strings, category, translated: {}), category.label);
      expect(categoryLabel(strings, category), isNotEmpty);
    }
  });

  test('a translated label wins over the one in core', () {
    expect(categoryLabel(strings, ModuleCategory.indexers), 'Indexer search');
    expect(
      categoryLabel(
        strings,
        ModuleCategory.movies,
        translated: {ModuleCategory.movies: (_) => 'Films'},
      ),
      'Films',
    );
  });

  test('the labels of the existing categories are unchanged', () {
    expect(
      {
        for (final category in ModuleCategory.values)
          category: categoryLabel(strings, category),
      },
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
