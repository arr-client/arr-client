import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class VisibleWatch extends ConsumerStatefulWidget {
  const VisibleWatch({
    required this.watch,
    required this.child,
    this.enabled = true,
    super.key,
  });

  final void Function() Function(WidgetRef ref) watch;

  final bool enabled;

  final Widget child;

  @override
  ConsumerState<VisibleWatch> createState() => _VisibleWatchState();
}

class _VisibleWatchState extends ConsumerState<VisibleWatch> {
  void Function()? _release;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(VisibleWatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) _sync();
  }

  void _sync() {
    if (widget.enabled && TickerMode.valuesOf(context).enabled) {
      _release ??= widget.watch(ref);
    } else {
      _release?.call();
      _release = null;
    }
  }

  @override
  void dispose() {
    _release?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
