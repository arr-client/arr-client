import 'package:material_ui/material_ui.dart';

import 'generated/ui_localizations.dart';

const List<LocalizationsDelegate<Object?>> uiLocalizationsDelegates = [
  UiLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
