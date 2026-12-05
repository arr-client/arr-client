import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

final class UnreadFailures {
  int count = 0;
  int round = 0;
}

final _unread = Expando<UnreadFailures>();
final _lasting = Expando<List<_Lasting>>();

UnreadFailures unreadFailuresOf(ScaffoldMessengerState messenger) =>
    _unread[messenger] ??= UnreadFailures();

final class _Lasting {
  _Lasting(this.snackBar);
  final SnackBar snackBar;
}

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

void clearScreenMessages(ScaffoldMessengerState messenger) {
  final keep = [...?_lasting[messenger]];
  _lasting[messenger]?.clear();
  final unread = unreadFailuresOf(messenger);
  unread
    ..count = 0
    ..round += 1;
  messenger.clearSnackBars();
  for (final entry in keep) {
    showLastingSnackBar(messenger, entry.snackBar);
  }
}

class ScreenMessages extends StatefulWidget {
  const ScreenMessages({
    required this.screen,
    required this.changes,
    required this.child,
    super.key,
  });

  final Object? Function() screen;

  final Listenable changes;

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
