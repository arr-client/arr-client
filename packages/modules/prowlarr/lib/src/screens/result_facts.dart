library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';

List<String> resultFacts(BuildContext context, Release release) {
  final strings = ProwlarrLocalizations.of(context);
  final raw = release.rawJson;
  final categories = <String>{
    if (raw['categories'] case final List<Object?> list)
      for (final category in list)
        if (category case {'name': final String name}) ?serverText(name),
  };
  final files = _count(raw['files']);
  final grabs = _count(raw['grabs']);
  final published = switch (raw['publishDate']) {
    final String text => DateTime.tryParse(text),
    _ => null,
  };
  final flags = <String>[
    if (raw['indexerFlags'] case final List<Object?> list)
      for (final flag in list)
        if (flag is String) ?_flagName(context, flag),
  ];
  return [
    if (categories.isNotEmpty) strings.resultCategories(categories.join(', ')),
    if (files != null) strings.resultFiles(files),
    if (grabs != null) strings.resultGrabs(grabs),
    if (published != null)
      strings.resultPublished(formatMediumDay(context, published)),
    if (flags.isNotEmpty)
      UiLocalizations.of(context).releaseFlags(flags.join(', ')),
  ];
}

int? _count(Object? value) => switch (value) {
  final num number when number.isFinite && number > 0 => number.toInt(),
  _ => null,
};

String? _flagName(BuildContext context, String flag) {
  final strings = ProwlarrLocalizations.of(context);
  return switch (flag.toLowerCase()) {
    'freeleech' => releaseFlagName(context, ReleaseFlag.freeleech),
    'halfleech' => releaseFlagName(context, ReleaseFlag.halfleech),
    'doubleupload' => releaseFlagName(context, ReleaseFlag.doubleUpload),
    'internal' => releaseFlagName(context, ReleaseFlag.internal),
    'scene' => releaseFlagName(context, ReleaseFlag.scene),
    'freeleech75' => releaseFlagName(context, ReleaseFlag.freeleech75),
    'freeleech25' => releaseFlagName(context, ReleaseFlag.freeleech25),
    'nuked' => releaseFlagName(context, ReleaseFlag.nuked),
    'exclusive' => strings.resultFlagExclusive,
    'neutralleech' => strings.resultFlagNeutralLeech,
    _ => null,
  };
}
