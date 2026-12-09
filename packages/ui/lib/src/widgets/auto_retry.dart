library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

bool isAutoRetryable(ServiceFailure failure) => switch (failure) {
  Unreachable() || DnsFailure() || ServerError() => true,
  RenamingRefused(:final unread?) => isAutoRetryable(unread),
  _ => false,
};

class AutoRetryGate {
  AutoRetryGate({this.stagger = const Duration(milliseconds: 300)});

  final Duration stagger;
  final List<VoidCallback> _queue = [];
  Timer? _timer;

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _queue.clear();
  }

  void run(VoidCallback task) {
    _queue.add(task);
    _pump();
  }

  void _pump() {
    if (_timer != null || _queue.isEmpty) return;
    _queue.removeAt(0)();
    _timer = Timer(stagger, () {
      _timer = null;
      _pump();
    });
  }
}

class AutoRetryPolicy {
  const AutoRetryPolicy({
    this.reconnected,
    this.gate,
    this.interval = const Duration(minutes: 1),
    this.minGap = const Duration(seconds: 15),
  });

  final AutoRetryGate? gate;

  final Stream<void>? reconnected;

  final Duration interval;

  final Duration minGap;
}

class AutoRetryScope extends InheritedWidget {
  const AutoRetryScope({required this.policy, required super.child, super.key});

  final AutoRetryPolicy policy;

  static AutoRetryPolicy of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AutoRetryScope>()?.policy ??
      const AutoRetryPolicy();

  @override
  bool updateShouldNotify(AutoRetryScope oldWidget) =>
      oldWidget.policy != policy;
}

class AutoRetry extends StatefulWidget {
  const AutoRetry({
    required this.failure,
    required this.onRetry,
    required this.child,
    super.key,
  });

  final ServiceFailure failure;

  final VoidCallback onRetry;

  final Widget child;

  @override
  State<AutoRetry> createState() => _AutoRetryState();
}

class _AutoRetryState extends State<AutoRetry> with WidgetsBindingObserver {
  Timer? _periodic;
  Timer? _cooldown;
  StreamSubscription<void>? _reconnects;
  AutoRetryPolicy? _policy;
  bool _visible = true;
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _resumed = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    final shown = visible && !_visible;
    _visible = visible;
    final policy = AutoRetryScope.of(context);
    if (policy != _policy) {
      _policy = policy;
      unawaited(_reconnects?.cancel());
      _reconnects = policy.reconnected?.listen((_) => _fire());
      _arm();
    }
    if (shown) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fire());
    }
  }

  @override
  void didUpdateWidget(AutoRetry oldWidget) {
    super.didUpdateWidget(oldWidget);
    _arm();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _resumed) return;
    _resumed = resumed;
    _arm();
    if (resumed) _fire();
  }

  void _arm() {
    _periodic?.cancel();
    _periodic = null;
    final policy = _policy;
    if (policy == null || !_resumed || !isAutoRetryable(widget.failure)) return;
    _periodic = Timer.periodic(policy.interval, (_) => _fire());
  }

  void _fire() {
    final policy = _policy;
    if (!mounted ||
        policy == null ||
        !_visible ||
        !_resumed ||
        _cooldown != null ||
        !isAutoRetryable(widget.failure)) {
      return;
    }
    _cooldown = Timer(policy.minGap, () => _cooldown = null);
    void run() {
      if (mounted && _visible && _resumed) widget.onRetry();
    }

    if (policy.gate case final gate?) {
      gate.run(run);
    } else {
      run();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _periodic?.cancel();
    _cooldown?.cancel();
    unawaited(_reconnects?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
