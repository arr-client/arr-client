import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation/shell.dart';
import '../activity/queue/queue_controller.dart';
import '../calendar/today.dart';
import 'refresh_home.dart';
import 'requests_data.dart';

/// The least time between two reads that coming back to Home causes.
const homeReturnInterval = Duration(seconds: 10);

/// Keeps what Home shows current while the app stays open: reads it again when
/// the user comes back to it, and what was imported when an entry leaves a
/// queue, as one does once it is imported.
class HomeFreshness extends ConsumerStatefulWidget {
  const HomeFreshness({required this.child, super.key});

  final Widget child;

  /// Has [instanceId]'s requests of [which] read again when the user comes back
  /// to Home. Only for use just before opening a screen that may change them.
  /// Where coming back reads all of Home, that is the one read. [context] is
  /// below this widget.
  static void readRequestsOnReturn(
    BuildContext context,
    HomeRequests which,
    String instanceId,
  ) => context.findAncestorStateOfType<_HomeFreshnessState>()?._left.add((
    which: which,
    instanceId: instanceId,
  ));

  @override
  ConsumerState<HomeFreshness> createState() => _HomeFreshnessState();
}

class _HomeFreshnessState extends ConsumerState<HomeFreshness> {
  DateTime? _readAt;

  /// The ids last read of each instance's queue.
  final _queued = <String, Set<int>>{};

  /// The instances whose imports are being read, and those of them to read
  /// once more afterwards, so that at most one such read of each is under way.
  final _reading = <String>{};
  final _again = <String>{};

  /// What was asked to be read on the way back.
  final _left = <({HomeRequests which, String instanceId})>{};

  /// Whether the user has left Home and not come back.
  var _away = false;
  var _first = true;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      queueProvider,
      (_, queues) => _compare(queues),
      fireImmediately: true,
    );
  }

  void _compare(QueueState state) {
    for (final queue in state.queues) {
      final items = queue.items;
      // Only what was just read says what is no longer there.
      if (items == null || queue.isStale) continue;
      final id = queue.instance.instance.id;
      final now = {for (final item in items) item.id};
      final before = _queued[id];
      _queued[id] = now;
      if (before != null && before.any((item) => !now.contains(item))) {
        scheduleMicrotask(() => unawaited(_readImports(id)));
      }
    }
  }

  Future<void> _readImports(String instanceId) async {
    if (!_reading.add(instanceId)) {
      _again.add(instanceId);
      return;
    }
    do {
      _again.remove(instanceId);
      if (!mounted) break;
      await reloadImports(ref, instanceId: instanceId);
    } while (_again.contains(instanceId));
    _reading.remove(instanceId);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tickers are off behind another destination or page.
    final visible = TickerMode.valuesOf(context).enabled;
    // They are on again as soon as a swipe back begins, with the user still on
    // the page above and free to stay there. Only with nothing above Home is
    // the user back.
    final onTop =
        ShellCurrent.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    final first = _first;
    _first = false;
    // A screen opened from a section can be left before it has hidden Home.
    if (!visible || (!onTop && _left.isNotEmpty)) {
      _away = true;
    } else if (onTop && (first || _away)) {
      _away = false;
      _shown(first: first);
    }
  }

  void _shown({required bool first}) {
    final left = {..._left};
    _left.clear();
    final now = ref.read(clockProvider)();
    // The first time, everything is being read anyway. A clock set back must
    // not stop the reading.
    final last = _readAt;
    if (last != null && now.difference(last).abs() < homeReturnInterval) {
      if (left.isNotEmpty) scheduleMicrotask(() => _readRequests(left));
      return;
    }
    _readAt = now;
    if (first) return;
    scheduleMicrotask(() {
      if (mounted) unawaited(reloadHome(ref));
    });
  }

  void _readRequests(Set<({HomeRequests which, String instanceId})> left) {
    if (!mounted) return;
    for (final (:which, :instanceId) in left) {
      unawaited(
        ref
            .read(homeRequestsProvider(which).notifier)
            .reload(instanceId: instanceId),
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
