library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'message_page.dart';

class ReadFailedMessage extends StatelessWidget {
  const ReadFailedMessage({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => StateMessage(
    icon: Icons.error_outline,
    message: AppLocalizations.of(context).loadFailed,
    announce: true,
    action: _RetryButton(onRetry: onRetry),
  );
}

class ReadFailedPage extends StatelessWidget {
  const ReadFailedPage({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => MessagePage(
    icon: Icons.error_outline,
    message: AppLocalizations.of(context).loadFailed,
    announce: true,
    action: _RetryButton(onRetry: onRetry),
  );
}

class _RetryButton extends StatelessWidget {
  const _RetryButton({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onRetry,
    child: Text(UiLocalizations.of(context).retry),
  );
}
