import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// How many failures each messenger has yet to see dismissed, and which round
/// of clearing the count belongs to.
final class UnreadFailures {
  int count = 0;
  int round = 0;
}

final _unread = Expando<UnreadFailures>();
final _lasting = Expando<List<_Lasting>>();

/// The failures of [messenger] that have not been dismissed.
UnreadFailures unreadFailuresOf(ScaffoldMessengerState messenger) =>
    _unread[messenger] ??= UnreadFailures();

final class _Lasting {
  _Lasting(this.snackBar);
  final SnackBar snackBar;
}

/// Shows [snackBar] and keeps it when the screen changes.
///
/// Every message is about the screen it was shown on, and goes when the user
/// leaves that screen (see [ScreenMessages]). Use this only for what the app
/// says about a screen it has itself just closed, such as "Service saved", and
/// so is still wanted on the one that follows.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showLastingSnackBar(
  ScaffoldMessengerState messenger,
  SnackBar snackBar,
) {
  final entry = _Lasting(snackBar);
  final entries = _lasting[messenger] ??= [];
  entries.add(entry);
  final controller = messenger.showSnackBar(snackBar);
  controller.closed.then((_) => entries.remove(entry));
  return controller;
}

/// Removes every message of [messenger], but those shown by
/// [showLastingSnackBar].
void clearScreenMessages(ScaffoldMessengerState messenger) {
  final keep = [...?_lasting[messenger]];
  _lasting[messenger]?.clear();
  // What was queued behind a failure never reports closing.
  final unread = unreadFailuresOf(messenger);
  unread
    ..count = 0
    ..round += 1;
  messenger.clearSnackBars();
  for (final entry in keep) {
    showLastingSnackBar(messenger, entry.snackBar);
  }
}

/// Removes the messages of the screen the user leaves.
///
/// A message tells what happened on the screen it was shown on, so it means
/// nothing on another one: not after going back, nor on another tab, nor in
/// another profile. Place this below the `ScaffoldMessenger`, above the
/// screens. [screen] answers what identifies the screen the user is on, and is
/// asked again whenever [changes] notifies or this is rebuilt; a different
/// answer clears the messages. Messages shown by [showLastingSnackBar] stay.
class ScreenMessages extends StatefulWidget {
  /// Clears the messages whenever [screen] answers differently.
  const ScreenMessages({
    required this.screen,
    required this.changes,
    required this.child,
    super.key,
  });

  /// Equal for as long as the user is on the same screen.
  final Object? Function() screen;

  /// Notifies when the user may have gone to another screen.
  final Listenable changes;

  /// The screens.
  final Widget child;

  @override
  State<ScreenMessages> createState() => _ScreenMessagesState();
}

class _ScreenMessagesState extends State<ScreenMessages> {
  late Object? _shown;

  @override
  void initState() {
    super.initState();
    _shown = widget.screen();
    widget.changes.addListener(_check);
  }

  @override
  void didUpdateWidget(ScreenMessages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.changes != oldWidget.changes) {
      oldWidget.changes.removeListener(_check);
      widget.changes.addListener(_check);
    }
    _check();
  }

  @override
  void dispose() {
    widget.changes.removeListener(_check);
    super.dispose();
  }

  void _check() {
    final now = widget.screen();
    if (now == _shown) return;
    _shown = now;
    // At once, so that what is shown after the change is not taken with it.
    // While building, which changes the messenger must not, after the frame.
    final building = switch (SchedulerBinding.instance.schedulerPhase) {
      SchedulerPhase.persistentCallbacks ||
      SchedulerPhase.midFrameMicrotasks => true,
      _ => false,
    };
    if (!building) {
      _clear();
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) => _clear());
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _clear() {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) clearScreenMessages(messenger);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
