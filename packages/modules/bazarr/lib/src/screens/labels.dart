library;

import 'package:core/core.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';

String languageLabel(BazarrLocalizations strings, SubtitleLanguage language) {
  final code = serverText(language.code) ?? strings.unknownLanguage;
  return switch ((language.forced, language.hi)) {
    (true, true) => strings.languageForcedHi(code),
    (true, false) => strings.languageForced(code),
    (false, true) => strings.languageHi(code),
    (false, false) => code,
  };
}

String languageList(
  BazarrLocalizations strings,
  Iterable<SubtitleLanguage> languages,
) => languages.map((language) => languageLabel(strings, language)).join(', ');

final _afterSeparator = RegExp(r'(?<=[/\\])');

String pathText(String path) =>
    path.split(_afterSeparator).map((part) => serverText(part) ?? '').join();
