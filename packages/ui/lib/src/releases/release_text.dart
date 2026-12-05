library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../format/server_text.dart';
import '../l10n/generated/ui_localizations.dart';

String releaseTitle(BuildContext context, Release release) =>
    serverText(release.title) ?? UiLocalizations.of(context).releaseNoTitle;

List<String> releaseRejections(BuildContext context, Release release) => [
  for (final reason in release.rejections)
    serverText(reason) ?? UiLocalizations.of(context).releaseReasonMissing,
];

String? releaseIndexerName(Release release) => serverText(release.indexer);

String? releaseQualityName(Release release) =>
    serverText(release.quality?.name);

List<String> releaseLanguageNames(Release release) => [
  for (final language in release.languages) ?serverText(language.name),
];

String releaseFlagName(BuildContext context, ReleaseFlag flag) {
  final strings = UiLocalizations.of(context);
  return switch (flag) {
    ReleaseFlag.freeleech => strings.releaseFlagFreeleech,
    ReleaseFlag.halfleech => strings.releaseFlagHalfleech,
    ReleaseFlag.doubleUpload => strings.releaseFlagDoubleUpload,
    ReleaseFlag.internal => strings.releaseFlagInternal,
    ReleaseFlag.scene => strings.releaseFlagScene,
    ReleaseFlag.freeleech75 => strings.releaseFlagFreeleech75,
    ReleaseFlag.freeleech25 => strings.releaseFlagFreeleech25,
    ReleaseFlag.nuked => strings.releaseFlagNuked,
  };
}

List<String> releaseFlagNames(BuildContext context, Release release) => [
  for (final flag in ReleaseFlag.values)
    if (release.flags.contains(flag)) releaseFlagName(context, flag),
];
