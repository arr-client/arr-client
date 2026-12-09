import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';

class MonitorToggle extends StatelessWidget {
  const MonitorToggle({
    required this.label,
    required this.value,
    required this.saving,
    required this.onChanged,
    super.key,
  });

  final String label;

  final bool value;

  final bool saving;

  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = UiLocalizations.of(context);
    final callback = saving ? null : onChanged;
    return Semantics(
      toggled: value,
      enabled: callback != null,
      label: label,
      onTap: callback == null ? null : () => callback(!value),
      excludeSemantics: true,
      child: InkWell(
        onTap: callback == null ? null : () => callback(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(child: Text(strings.monitored)),
              const SizedBox(width: 8),
              Switch(value: value, onChanged: callback),
            ],
          ),
        ),
      ),
    );
  }
}
