import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import 'share_title.dart';

abstract interface class TextSharer {
  Future<void> share(String text);
}

final class SystemTextSharer implements TextSharer {
  const SystemTextSharer();

  static const channel = MethodChannel('io.github.arrclient.app/share');

  @override
  Future<void> share(String text) =>
      channel.invokeMethod<void>('shareText', text);
}

class TextSharerScope extends InheritedWidget {
  const TextSharerScope({
    required this.sharer,
    required super.child,
    super.key,
  });

  final TextSharer sharer;

  static TextSharer of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TextSharerScope>()?.sharer ??
      const SystemTextSharer();

  @override
  bool updateShouldNotify(TextSharerScope oldWidget) =>
      sharer != oldWidget.sharer;
}

class ShareTitleButton extends StatelessWidget {
  const ShareTitleButton(this.shared, {super.key});

  final ShareTitle shared;

  Future<void> _share(BuildContext context) async {
    final strings = UiLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final sharer = TextSharerScope.of(context);
    try {
      await sharer.share(shared.text(strings));
    } on Object {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(strings.shareFailed)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = UiLocalizations.of(context).shareTitle;
    return IconButton(
      icon: const Icon(Icons.share_outlined),
      tooltip: label,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: () => unawaited(_share(context)),
    );
  }
}
