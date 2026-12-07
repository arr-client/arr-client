library;

import 'package:core/core.dart';

import '../../src/l10n/generated/app_localizations.dart';

final _translated = <ModuleCategory, String Function(AppLocalizations)>{
  ModuleCategory.movies: (strings) => strings.categoryMovies,
  ModuleCategory.series: (strings) => strings.categorySeries,
  ModuleCategory.music: (strings) => strings.categoryMusic,
  ModuleCategory.books: (strings) => strings.categoryBooks,
  ModuleCategory.subtitles: (strings) => strings.categorySubtitles,
  ModuleCategory.indexers: (strings) => strings.categoryIndexers,
  ModuleCategory.requests: (strings) => strings.categoryRequests,
  ModuleCategory.downloadClient: (strings) => strings.categoryDownloadClient,
};

String categoryLabel(
  AppLocalizations strings,
  ModuleCategory category, {
  Map<ModuleCategory, String Function(AppLocalizations)>? translated,
}) => (translated ?? _translated)[category]?.call(strings) ?? category.label;
