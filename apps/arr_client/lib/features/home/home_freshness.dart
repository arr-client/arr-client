import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../activity/queue/queue_controller.dart';
import '../calendar/today.dart';
import 'refresh_home.dart';

const homeReturnInterval = Duration(seconds: 10);

class HomeFreshness extends ConsumerStatefulWidget {
  const HomeFreshness({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<HomeFreshness> createState() => _HomeFreshnessState();
}

class _HomeFreshnessState extends ConsumerState<HomeFreshness> {
  DateTime? _readAt;

  final _queued = <String, Set<int>>{};

  final _reading = <String>{};
  final _again = <String>{};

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
    final visible = TickerMode.valuesOf(context).enabled;
    final onTop =
        ShellCurrent.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    final first = _first;
    _first = false;
    if (!visible) {
      _away = true;
    } else if (onTop && (first || _away)) {
      _away = false;
      _shown(first: first);
    }
  }

  void _shown({required bool first}) {
    final now = ref.read(clockProvider)();
    final last = _readAt;
    if (last != null && now.difference(last).abs() < homeReturnInterval) {
      return;
    }
    _readAt = now;
    if (first) return;
    scheduleMicrotask(() {
      if (mounted) unawaited(reloadHome(ref));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
