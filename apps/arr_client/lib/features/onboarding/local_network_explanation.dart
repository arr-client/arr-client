library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

Future<bool> explainLocalNetwork(BuildContext context) async {
  final strings = AppLocalizations.of(context);
  final goOn = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(strings.localNetworkTitle),
      content: Text(strings.localNetworkExplanation),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(UiLocalizations.of(context).cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(strings.localNetworkContinue),
        ),
      ],
    ),
  );
  return goOn ?? false;
}

Future<bool> explainLocalNetworkDenied(BuildContext context) async {
  final strings = AppLocalizations.of(context);
  final open = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(strings.localNetworkDeniedTitle),
      content: Text(strings.localNetworkDeniedExplanation),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(strings.localNetworkNotNow),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(strings.localNetworkOpenSettings),
        ),
      ],
    ),
  );
  return open ?? false;
}
