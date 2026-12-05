import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

class LicensesScreen extends StatelessWidget {
  const LicensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return LicensePage(
      applicationName: strings.appName,
      applicationVersion: appBuildName,
      applicationLegalese: strings.appLegalNotice,
    );
  }
}
