import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../src/l10n/generated/app_localizations.dart';

bool isWebPage(Uri url) =>
    (url.isScheme('http') || url.isScheme('https')) && url.host.isNotEmpty;

Future<void> openWebPage(BuildContext context, Uri url) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = AppLocalizations.of(context).homeLinkFailed('$url');
  var opened = false;
  try {
    opened = await launchUrl(url, mode: LaunchMode.externalApplication);
  } on Exception catch (_) {}
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
}
