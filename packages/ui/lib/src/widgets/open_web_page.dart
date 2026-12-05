import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> openExternalPage(
  BuildContext context,
  Uri url, {
  required String failedMessage,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(url, mode: LaunchMode.externalApplication);
  } on Exception catch (_) {}
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(failedMessage)));
}
