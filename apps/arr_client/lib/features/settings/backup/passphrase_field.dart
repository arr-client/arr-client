/// A field for the passphrase of an export file.
library;

import 'package:material_ui/material_ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';

/// Hidden unless the user asks to see it. The keyboard is told not to learn,
/// suggest or correct what is typed.
class PassphraseField extends StatefulWidget {
  const PassphraseField({
    required this.controller,
    required this.label,
    this.helper,
    this.error,
    this.enabled = true,
    this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? helper;
  final String? error;
  final bool enabled;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PassphraseField> createState() => _PassphraseFieldState();
}

class _PassphraseFieldState extends State<PassphraseField> {
  var _shown = false;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return TextField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: !_shown,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: TextInputType.visiblePassword,
      onSubmitted: widget.onSubmitted,
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        labelText: widget.label,
        helperText: widget.helper,
        helperMaxLines: 4,
        errorText: widget.error,
        errorMaxLines: 4,
        suffixIcon: IconButton(
          tooltip: _shown
              ? strings.backupHidePassphrase
              : strings.backupShowPassphrase,
          icon: Icon(
            _shown ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
          onPressed: () => setState(() => _shown = !_shown),
        ),
      ),
    );
  }
}
