library;

import 'package:core/core.dart';

import '../../src/l10n/generated/app_localizations.dart';

class ImportText {
  const ImportText(this.strings, this.kind);

  final AppLocalizations strings;
  final MediaKind kind;

  bool get _movies => kind == MediaKind.movie;

  bool get _music => kind == MediaKind.artist;

  String get link => _music
      ? strings.musicImportLink
      : _movies
      ? strings.movieImportLink
      : strings.seriesImportLink;

  String get title => _music
      ? strings.musicImportTitle
      : _movies
      ? strings.movieImportTitle
      : strings.seriesImportTitle;

  String get intro => _music
      ? strings.musicImportIntro
      : _movies
      ? strings.movieImportIntro
      : strings.seriesImportIntro;

  String get optionsHeading => _music
      ? strings.musicImportOptionsHeading
      : _movies
      ? strings.movieImportOptionsHeading
      : strings.seriesImportOptionsHeading;

  String noFolders(String root) => _music
      ? strings.musicImportNoFolders(root)
      : _movies
      ? strings.movieImportNoFolders(root)
      : strings.seriesImportNoFolders(root);

  String get noRoot => _music
      ? strings.musicImportNoRoot
      : _movies
      ? strings.movieImportNoRoot
      : strings.seriesImportNoRoot;

  String get duplicate => _music
      ? strings.musicImportStateDuplicate
      : _movies
      ? strings.movieImportStateDuplicate
      : strings.seriesImportStateDuplicate;

  String get chooseTitle => _music
      ? strings.musicImportChooseTitle
      : _movies
      ? strings.movieImportChooseTitle
      : strings.seriesImportChooseTitle;

  String get searchLabel => _music
      ? strings.musicImportSearchLabel
      : _movies
      ? strings.movieImportSearchLabel
      : strings.seriesImportSearchLabel;

  String get noResults => _music
      ? strings.musicImportNoResults
      : _movies
      ? strings.movieImportNoResults
      : strings.seriesImportNoResults;

  String add(int count) => _music
      ? strings.musicImportAdd(count)
      : _movies
      ? strings.movieImportAdd(count)
      : strings.seriesImportAdd(count);

  String confirmTitle(int count) => _music
      ? strings.musicImportConfirmTitle(count)
      : _movies
      ? strings.movieImportConfirmTitle(count)
      : strings.seriesImportConfirmTitle(count);

  String confirmBody(int count, String name) => _music
      ? strings.musicImportConfirmBody(count, name)
      : _movies
      ? strings.movieImportConfirmBody(count, name)
      : strings.seriesImportConfirmBody(count, name);

  String get confirmSearches => _music
      ? strings.musicImportConfirmSearches
      : _movies
      ? strings.movieImportConfirmSearches
      : strings.seriesImportConfirmSearches;

  String get chooseHint =>
      _music ? strings.musicImportChooseHint : strings.movieImportChooseHint;

  String get conflict => _music
      ? strings.musicImportConflict
      : _movies
      ? strings.movieImportConflict
      : strings.seriesImportConflict;
}
