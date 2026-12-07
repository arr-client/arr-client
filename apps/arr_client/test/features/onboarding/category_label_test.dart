library;

import 'dart:ui';

import 'package:arr_client/features/onboarding/category_label.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final strings = lookupAppLocalizations(const Locale('en'));

  test(
    'the translated English text of every category equals its core label',
    () {
      for (final category in ModuleCategory.values) {
        expect(
          categoryLabel(strings, category),
          category.label,
          reason: '$category',
        );
      }
    },
  );

  test('a category without a translation shows its core label '
      '(a stand-in: an enum cannot gain a value in a test)', () {
    for (final category in ModuleCategory.values) {
      expect(categoryLabel(strings, category, translated: {}), category.label);
      expect(category.label, isNotEmpty);
    }
  });

  test('a translated label wins over the one in core', () {
    expect(
      categoryLabel(
        strings,
        ModuleCategory.movies,
        translated: {ModuleCategory.movies: (_) => 'Films'},
      ),
      'Films',
    );
  });
}
