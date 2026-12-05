import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String target,
  required String consequence,
  required String confirmLabel,
  Widget? options,
  bool destructive = true,
  bool readFirst = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => _ConfirmDialog(
      title: title,
      target: target,
      consequence: consequence,
      confirmLabel: confirmLabel,
      options: options,
      destructive: destructive,
      readFirst: readFirst,
    ),
  );
  return confirmed ?? false;
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.title,
    required this.target,
    required this.consequence,
    required this.confirmLabel,
    required this.options,
    required this.destructive,
    required this.readFirst,
  });

  final String title;
  final String target;
  final String consequence;
  final String confirmLabel;
  final Widget? options;
  final bool destructive;
  final bool readFirst;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _end = GlobalKey();

  late var _read = !widget.readFirst;

  void _look() {
    final marker = _end.currentContext;
    if (!mounted || _read || marker == null) return;
    final box = marker.findRenderObject()! as RenderBox;
    final position = Scrollable.of(marker).position;
    final viewport = RenderAbstractViewport.of(box);
    final first = viewport.getOffsetToReveal(box, 1).offset;
    final last = viewport.getOffsetToReveal(box, 0).offset;
    if (position.viewportDimension > 0 &&
        position.pixels >= first - 0.5 &&
        position.pixels <= last + 0.5) {
      setState(() => _read = true);
    }
  }

  bool _lookLater() {
    if (!_read) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _look())
        ..ensureVisualUpdate();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = UiLocalizations.of(context);
    final options = widget.options;
    _lookLater();
    final confirm = FilledButton(
      style: widget.destructive
          ? FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            )
          : null,
      onPressed: _read ? () => Navigator.pop(context, true) : null,
      child: Text(widget.confirmLabel),
    );
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) => _lookLater(),
      child: NotificationListener<ScrollNotification>(
        onNotification: (_) => _lookLater(),
        child: AlertDialog(
          scrollable: true,
          title: Text(widget.title),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.target, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(widget.consequence),
              SizedBox(key: _end, width: double.infinity),
              if (options != null) ...[const SizedBox(height: 16), options],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel),
            ),
            if (_read)
              confirm
            else
              MergeSemantics(
                child: Semantics(
                  hint: strings.confirmReadFirst,
                  child: confirm,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
