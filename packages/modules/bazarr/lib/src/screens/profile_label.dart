library;

import 'package:core/core.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/language_profile.dart';

String profileName(BazarrLocalizations strings, LanguageProfile profile) =>
    serverText(profile.name) ?? strings.profileNumbered(profile.id);

String? profileFactOf(
  BazarrLocalizations strings,
  SubtitleTitle title,
  ViewState<List<LanguageProfile>> profiles,
) {
  final id = title.profileId;
  if (id == null) return null;
  final named = switch (profiles) {
    ViewData(:final value) => value.where((profile) => profile.id == id),
    _ => const <LanguageProfile>[],
  };
  if (named.isNotEmpty) {
    return strings.profileFact(profileName(strings, named.first));
  }
  return switch (profiles) {
    ViewLoading() => null,
    _ => strings.profileFact(strings.profileNumbered(id)),
  };
}

int titlesUsing(LanguageProfile profile, Iterable<SubtitleTitle> titles) =>
    titles.where((title) => title.profileId == profile.id).length;
