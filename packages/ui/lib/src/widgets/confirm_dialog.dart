import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';

/// Asks the user to confirm an action, returning true only if they press the
/// confirm button. Cancel, the back button and a tap outside return false.
///
/// All texts are localized by the caller. [target] names what is acted on, for
/// example the title of a movie or a number of selected items, and
/// [consequence] says what will happen to it. [confirmLabel] says what the
/// button does, such as "Delete movie".
///
/// [options] are choices shown above the buttons, such as whether to delete
/// files. The widget holds its own state and reports changes to the caller.
///
/// The dialog scrolls with its buttons in place, so keep [target] short: a long
/// one pushes [consequence] out of sight. A list of what is acted on goes in
/// [options], which follow it.
///
/// With [readFirst] the confirm button is disabled until the end of
/// [consequence] has been in sight. For a consequence that must be read and may
/// not fit the screen.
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
  /// Marks where the consequence ends.
  final _end = GlobalKey();

  late var _read = !widget.readFirst;

  /// Notes whether the end of the consequence is in sight now. Once it has
  /// been, scrolling back up does not take that away.
  void _look() {
    final marker = _end.currentContext;
    if (!mounted || _read || marker == null) return;
    final box = marker.findRenderObject()! as RenderBox;
    final position = Scrollable.of(marker).position;
    final viewport = RenderAbstractViewport.of(box);
    // Scrolled this far, the end is at the bottom of the view, and at the top.
    // Further either way it is out of sight: below, or already past, as after
    // the screen is turned.
    final first = viewport.getOffsetToReveal(box, 1).offset;
    final last = viewport.getOffsetToReveal(box, 0).offset;
    // Half a pixel for rounding.
    if (position.viewportDimension > 0 &&
        position.pixels >= first - 0.5 &&
        position.pixels <= last + 0.5) {
      setState(() => _read = true);
    }
  }

  /// Looks once the frame is laid out.
  bool _lookLater() {
    if (!_read) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _look())
        // The change may be told after its frame, with no other one coming.
        ..ensureVisualUpdate();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = UiLocalizations.of(context);
    final options = widget.options;
    // The first look: the consequence may be in sight as the dialog opens.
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
    // Told of every change of layout that moves the end of a consequence too
    // long for the view, as when the screen or the text size changes.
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
              // Merged, so that the hint is read with the button.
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
