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
