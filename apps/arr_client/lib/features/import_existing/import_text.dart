library;

import 'package:core/core.dart';

import '../../src/l10n/generated/app_localizations.dart';

class ImportText {
  const ImportText(this.strings, this.kind);

  final AppLocalizations strings;
  final MediaKind kind;

  bool get _movies => kind == MediaKind.movie;

  String get link =>
      _movies ? strings.movieImportLink : strings.seriesImportLink;

  String get title =>
      _movies ? strings.movieImportTitle : strings.seriesImportTitle;

  String get intro =>
      _movies ? strings.movieImportIntro : strings.seriesImportIntro;

  String get optionsHeading => _movies
      ? strings.movieImportOptionsHeading
      : strings.seriesImportOptionsHeading;

  String noFolders(String root) => _movies
      ? strings.movieImportNoFolders(root)
      : strings.seriesImportNoFolders(root);

  String get noRoot =>
      _movies ? strings.movieImportNoRoot : strings.seriesImportNoRoot;

  String get duplicate => _movies
      ? strings.movieImportStateDuplicate
      : strings.seriesImportStateDuplicate;

  String get chooseTitle => _movies
      ? strings.movieImportChooseTitle
      : strings.seriesImportChooseTitle;

  String get searchLabel => _movies
      ? strings.movieImportSearchLabel
      : strings.seriesImportSearchLabel;

  String get noResults =>
      _movies ? strings.movieImportNoResults : strings.seriesImportNoResults;

  String add(int count) =>
      _movies ? strings.movieImportAdd(count) : strings.seriesImportAdd(count);

  String confirmTitle(int count) => _movies
      ? strings.movieImportConfirmTitle(count)
      : strings.seriesImportConfirmTitle(count);

  String confirmBody(int count, String name) => _movies
      ? strings.movieImportConfirmBody(count, name)
      : strings.seriesImportConfirmBody(count, name);

  String get confirmSearches => _movies
      ? strings.movieImportConfirmSearches
      : strings.seriesImportConfirmSearches;

  String get conflict =>
      _movies ? strings.movieImportConflict : strings.seriesImportConflict;
}
