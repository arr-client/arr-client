import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart' as ui;

import '../../src/l10n/generated/app_localizations.dart';

bool isWebPage(Uri url) =>
    (url.isScheme('http') || url.isScheme('https')) && url.host.isNotEmpty;

Future<void> openWebPage(BuildContext context, Uri url) => ui.openExternalPage(
  context,
  url,
  failedMessage: AppLocalizations.of(context).homeLinkFailed('$url'),
);
