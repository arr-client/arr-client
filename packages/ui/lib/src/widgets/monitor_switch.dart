import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';

class MonitorSwitch extends StatelessWidget {
  const MonitorSwitch({
    required this.value,
    required this.saving,
    required this.onChanged,
    super.key,
  });

  final bool value;

  final bool saving;

  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = UiLocalizations.of(context);
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(strings.monitored),
      subtitle: saving
          ? LinearProgressIndicator(semanticsLabel: strings.monitorSaving)
          : null,
      value: value,
      onChanged: saving ? null : onChanged,
    );
  }
}
