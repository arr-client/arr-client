library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../certificate_review.dart';
import 'authority_import_screen.dart';

class TrustDecision extends StatefulWidget {
  const TrustDecision({
    required this.statement,
    required this.accept,
    required this.refuse,
    required this.url,
    required this.sha256,
    this.refusingIsPrimary = false,
    this.replacesPin = false,
    this.kept,
    super.key,
  });

  final String statement;

  final String accept;

  final String refuse;

  final Uri url;

  final String sha256;

  final bool refusingIsPrimary;

  final bool replacesPin;

  final String? kept;

  @override
  State<TrustDecision> createState() => _TrustDecisionState();
}

class _TrustDecisionState extends State<TrustDecision> {
  var _stated = false;

  Future<void> _useAuthority() async {
    final pem = await importAuthority(
      context,
      url: widget.url,
      replacesPin: widget.replacesPin,
    );
    if (pem == null || !mounted) return;
    Navigator.pop(context, CertificateTrust.authority(pem));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final accept = _stated
        ? () => Navigator.pop(
            context,
            CertificateTrust.certificate(widget.sha256),
          )
        : null;
    void refuse() => Navigator.pop(context, switch (widget.kept) {
      null => null,
      final pin => CertificateTrust.certificate(pin),
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _stated,
          onChanged: (value) => setState(() => _stated = value ?? false),
          title: Text(widget.statement),
        ),
        const SizedBox(height: 12),
        if (widget.refusingIsPrimary) ...[
          FilledButton(onPressed: refuse, child: Text(widget.refuse)),
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: accept,
            child: Text(widget.accept),
          ),
        ] else ...[
          FilledButton(onPressed: accept, child: Text(widget.accept)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: refuse, child: Text(widget.refuse)),
        ],
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => unawaited(_useAuthority()),
          child: Text(strings.certificateUseAuthority),
        ),
      ],
    );
  }
}
